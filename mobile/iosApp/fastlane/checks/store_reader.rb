require "spaceship"
require_relative "store_texts"

# Reads what App Store Connect has for the App Store. It only ever asks, and StorePage says what the answers mean.
# Apple's API: https://developer.apple.com/documentation/appstoreconnectapi
class StoreReader
  # Names the part, and not Apple's answer, which can have ids in it.
  class Problem < StandardError; end

  API = Spaceship::ConnectAPI
  VERSION_TEXTS = { "description" => :description, "keywords" => :keywords, "support_url" => :support_url, "marketing_url" => :marketing_url,
                    "promotional_text" => :promotional_text, "release_notes" => :whats_new }.freeze
  APP_TEXTS = { "name" => :name, "subtitle" => :subtitle, "privacy_url" => :privacy_policy_url }.freeze
  CATEGORIES = { "primary_category" => :primary_category, "primary_first_sub_category" => :primary_subcategory_one,
                 "primary_second_sub_category" => :primary_subcategory_two, "secondary_category" => :secondary_category }.freeze
  CONTACT = { "first name" => "contactFirstName", "last name" => "contactLastName", "telephone number" => "contactPhone", "email address" => "contactEmail" }.freeze
  SUBMISSIONS = %w[READY_FOR_REVIEW WAITING_FOR_REVIEW IN_REVIEW UNRESOLVED_ISSUES CANCELING].freeze

  # @param app [Spaceship::ConnectAPI::App]
  # @param version [String] ours
  def initialize(app, version:)
    @app = app
    @number = version
  end

  # Only where the version stands, which is quick.
  #
  # @return [Hash] for StorePage, which can then say what is settled, and nothing else
  def version
    @versions = part("the versions") { @app.get_app_store_versions(filter: { platform: "IOS" }) }
    # Ours, or the one that is in its place.
    @version = @versions.find { |version| version.version_string == @number } || @versions.max_by { |version| Time.parse(version.created_date) }
    { version: part("the version") { version_facts } }
  end

  # @return [Hash] everything for StorePage
  def facts
    known = version
    @info = part("the app information") { newest_info }
    {
      **known,
      update: @versions.any? { |version| %w[READY_FOR_DISTRIBUTION REPLACED_WITH_NEW_VERSION].include?(version.app_version_state) && version != @version },
      builds: part("the builds") { builds },
      submissions: part("the submissions") { submissions },
      texts: part("the texts") { texts },
      pictures: part("the screenshots") { pictures },
      categories: CATEGORIES.transform_values { |name| @info.public_send(name)&.id },
      age: part("the age rating") { { answers: one("v1/appInfos/#{@info.id}/ageRatingDeclaration")["attributes"], rating: @info.app_store_age_rating } },
      rights: @app.content_rights_declaration,
      prices: part("the price") { prices },
      countries: part("the countries") { countries },
      licence: part("the licence") { licence },
      contact: part("the contact for App Review") { contact }
    }
  end

  private

  def part(name)
    yield
  rescue StandardError => e
    raise Problem, "#{name} (#{e.class})"
  end

  # Once a version is in the App Store, there is a second set for the next one.
  def newest_info
    infos = API.get_app_infos(app_id: @app.id, includes: API::AppInfo::ESSENTIAL_INCLUDES).to_models
    infos.find { |info| !%w[READY_FOR_DISTRIBUTION REPLACED_WITH_NEW_INFO].include?(info.state) } || infos.fetch(0)
  end

  def version_facts
    return unless @version

    { number: @version.version_string, state: @version.app_version_state, copyright: @version.copyright, release: @version.release_type,
      phased: !one("v1/appStoreVersions/#{@version.id}/appStoreVersionPhasedRelease").nil?, build: @version.build&.version }
  end

  def builds
    found = API::Build.all(app_id: @app.id, version: @number, platform: "IOS").map do |build|
      detail = build.build_beta_detail
      testers = { "inside" => detail&.internal_build_state, "outside" => detail&.external_build_state }.select { |_, state| state == "IN_BETA_TESTING" }.keys
      { number: build.version, state: build.processing_state, expired: build.expired, testers: testers }
    end
    found + uploads.reject { |upload| found.any? { |build| build[:number] == upload[:number] } }
  end

  # An upload can fail before it becomes a build. Counted as fastlane does it for the next build number.
  # https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-builduploads
  def uploads
    filter = { cfBundleShortVersionString: @number, platform: "IOS", state: "PROCESSING,FAILED,COMPLETE" }
    API.get_build_uploads(app_id: @app.id, filter: filter, limit: 200).all_pages.flat_map(&:to_models).map do |upload|
      { number: upload.cf_build_version, state: upload.state["state"], expired: false, testers: [] }
    end
  end

  def submissions
    @app.get_review_submissions(filter: { platform: "IOS", state: SUBMISSIONS.join(",") }, includes: "items").map do |submission|
      { state: submission.state, items: (submission.items || []).size }
    end
  end

  def texts
    app = @info.get_app_info_localizations.find { |texts| texts.locale == StoreTexts::LANGUAGE }
    VERSION_TEXTS.transform_values { |name| version_texts&.public_send(name) }.merge(APP_TEXTS.transform_values { |name| app&.public_send(name) })
  end

  def version_texts
    @version_texts ||= @version&.get_app_store_version_localizations&.find { |texts| texts.locale == StoreTexts::LANGUAGE }
  end

  # Apple has worked through a picture when it is complete and has a checksum.
  def pictures
    (version_texts&.get_app_screenshot_sets || []).to_h do |set|
      found = (set.app_screenshots || []).map do |picture|
        { ready: picture.complete? && !picture.source_file_checksum.nil?, checksum: picture.source_file_checksum }
      end
      [set.screenshot_display_type, found]
    end
  end

  # The schedule itself proves nothing: Apple answers with one, for the USA, before any price is set. Its prices are
  # then a resource that does not exist, which fastlane turns into an empty list.
  # https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apppriceschedules-_id_-manualprices
  def prices
    schedule = @app.fetch_app_price_schedule
    schedule ? schedule.get_manual_prices.map { |price| Float(price.app_price_point.customer_price) } : []
  end

  # Does not exist until somebody has chosen countries, and Apple then answers 404. fastlane tells that from an app
  # that is not there. https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-appavailabilityv2
  def countries
    chosen = API.get_app_availability_v2(app_id: @app.id)
    return unless chosen

    list = API.get_app_territory_availabilities(app_availability_id: chosen.id).all_pages.flat_map(&:to_models)
    { new: chosen.available_in_new_territories,
      list: list.map { |country| { id: country.territory.id, on: country.available, statuses: country.content_statuses || [] } } }
  end

  # fastlane does not know this one.
  # https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-enduserlicenseagreement
  def licence
    own = one("v1/apps/#{@app.id}/endUserLicenseAgreement")
    return unless own

    pages = get("v1/endUserLicenseAgreements/#{own['id']}/territories", limit: 200).all_pages
    { text: own["attributes"]["agreementText"], countries: pages.flat_map { |page| page.body["data"] }.map { |country| country["id"] } }
  end

  # Only whether something is there. The details stay here.
  def contact
    details = @version && one("v1/appStoreVersions/#{@version.id}/appStoreReviewDetail")&.fetch("attributes")
    return unless details

    { set: CONTACT.transform_values { |name| !details[name].to_s.strip.empty? }, sign_in: details["demoAccountRequired"] == true, note: details["notes"] }
  end

  def one(path) = get(path).body["data"]

  def get(path, params = nil) = API.client.tunes_request_client.get(path, params)
end
