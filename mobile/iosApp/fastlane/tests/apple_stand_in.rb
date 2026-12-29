# Runs fastlane with a stand-in for Apple, for submit_test.rb. Everything that would go over the network ends here,
# below fastlane's own code. It knows an app that is ready for the App Store, in the form of Apple's answers.
#
# STAND_IN_CHANGES has what is different, as JSON: "meanwhile" from the question on, and "afterwards" once the version is
# sent. Every request that is not a GET goes to the file STAND_IN_LOG.
require "digest"
require "fastlane"
require "json"
require "spaceship"

class AppleStandIn < Faraday::Adapter
  APP = "1000000001"
  VERSION = "1.0.0"
  FASTLANE = File.join(Dir.pwd, "fastlane")
  COUNTRIES = %w[CHN DEU GBR USA VNM].freeze
  CHANGES = JSON.parse(ENV.fetch("STAND_IN_CHANGES", "{}")).freeze

  # The app, as fastlane and the owner have filled it in. "broken" is a part of a path that answers with an error,
  # "lost" swallows the answer to the submission, and "late" is how often the version still looks unsent after it.
  READY = {
    "state" => "PREPARE_FOR_SUBMISSION", "number" => VERSION, "release" => "MANUAL", "phased" => false, "chosen" => false,
    "rights" => "USES_THIRD_PARTY_CONTENT", "price" => "0.0", "offered" => %w[DEU GBR USA], "statuses" => [], "licence" => true,
    "contact" => true, "builds" => [{ "number" => "3" }], "uploads" => {}, "submission" => nil, "website" => 200, "refusal" => nil, "filled" => true,
    "team" => "MADEUPTEAM", "meanwhile" => {}, "afterwards" => {}, "broken" => nil, "lost" => false, "late" => 0
  }.freeze

  class << self
    def world = @world ||= READY.merge(CHANGES)

    def text(*path) = File.read(File.join(FASTLANE, *path), encoding: "UTF-8").strip
  end

  def call(env)
    super
    status, body = answer(env.method, env.url, env.body)
    File.write(ENV.fetch("STAND_IN_LOG"), "#{env.method.upcase} #{env.url.path} #{env.body}\n", mode: "a") unless %i[get head].include?(env.method)
    save_response(env, status, body && JSON.generate(body), { "Content-Type" => "application/json" })
    @app.call(env)
  end

  private

  def world = self.class.world
  def text(...) = self.class.text(...)

  def answer(method, url, body)
    return [500, { errors: [{ status: "500", code: "UNEXPECTED_ERROR", title: "An error" }] }] if world["broken"] && url.path.include?(world["broken"])
    return [world["website"], nil] if method == :head && url.host == "chessendgames.efedaniel.me"
    raise "Nothing stands in for #{method} #{url.host}" unless url.host == "api.appstoreconnect.apple.com"

    given = URI.decode_www_form(url.query.to_s).to_h
    return read(url.path.delete_prefix("/"), given) if method == :get

    change(method, url.path.delete_prefix("/"), JSON.parse(body)["data"])
  end

  # What an app has that nobody has filled in is as Apple answered on 28 December 2026.
  def read(path, given)
    case path
    when "v1/bundleIds" then list(thing("bundleIds", "bundle", identifier: "me.efedaniel.chessendgames", seedId: world["team"]))
    when "v1/apps"
      list(thing("apps", APP, bundleId: "me.efedaniel.chessendgames", name: "Chess Endgames Training", contentRightsDeclaration: world["rights"]))
    when "v1/builds" then builds(given)
    when "v1/apps/#{APP}/buildUploads" then uploads(given)
    when "v1/apps/#{APP}/appStoreVersions"
      states = given["filter[appVersionState]"]&.split(",")
      found = states.nil? || states.include?(world["state"]) ? [version] : []
      list(*found, included: [build("3")])
    when "v1/appStoreVersions/version" then [200, { data: version }]
    when "v1/appStoreVersions/version/appStoreVersionPhasedRelease"
      one(world["phased"] && thing("appStoreVersionPhasedReleases", "phased", phasedReleaseState: "INACTIVE"))
    when "v1/appStoreVersions/version/appStoreReviewDetail"
      one(world["contact"] && thing("appStoreReviewDetails", "review", contactFirstName: "Private-first", contactLastName: "Private-last",
                                                                       contactPhone: "Private-phone", contactEmail: "Private-email",
                                                                       demoAccountRequired: false, notes: text("metadata", "review_information", "notes.txt")))
    when "v1/appStoreVersions/version/appStoreVersionLocalizations"
      list(thing("appStoreVersionLocalizations", "texts", locale: "en-GB", **texts(description: "description", keywords: "keywords", supportUrl: "support_url",
                                                                                   marketingUrl: "marketing_url", promotionalText: "promotional_text")))
    when "v1/appStoreVersionLocalizations/texts/appScreenshotSets" then world["filled"] ? screenshots : list
    when "v1/apps/#{APP}/appInfos" then info
    when "v1/appInfos/info/ageRatingDeclaration"
      answers = JSON.parse(text("age_rating.json"))
      one(thing("ageRatingDeclarations", "age", **(world["filled"] ? answers : answers.transform_values { nil })))
    when "v1/appInfos/info/appInfoLocalizations"
      others = texts(subtitle: "subtitle", privacyPolicyUrl: "privacy_url")
      list(thing("appInfoLocalizations", "names", locale: "en-GB", name: text("metadata", "en-GB", "name.txt"), **others))
    when "v1/apps/#{APP}/appPriceSchedule" then price_schedule
    when "v1/appPriceSchedules/#{APP}/manualPrices" then prices
    when "v1/apps/#{APP}/appAvailabilityV2"
      world["offered"] ? one(thing("appAvailabilities", APP, availableInNewTerritories: false)) : gone("appAvailabilities")
    when "v2/appAvailabilities/#{APP}/territoryAvailabilities" then countries
    when "v1/apps/#{APP}/endUserLicenseAgreement"
      own = text("licence_agreement.txt").sub(/^\[The developer.*\z/m, "Private-address")
      one(world["licence"] && thing("endUserLicenseAgreements", "licence", agreementText: own))
    when "v1/endUserLicenseAgreements/licence/territories" then list(*COUNTRIES.map { |id| thing("territories", id) })
    when "v1/apps/#{APP}/reviewSubmissions"
      found = world["submission"] && given["filter[state]"].split(",").include?(world["submission"]["state"])
      list(*(found ? [submission] : []), included: [item])
    when "v1/reviewSubmissions/submission/items" then list(*(world["submission"]["items"].positive? ? [item] : []))
    else raise "Nothing stands in for GET #{path}"
    end
  end

  # The four steps of a submission. https://developer.apple.com/documentation/appstoreconnectapi/review-submissions
  def change(method, path, data)
    case [method, path]
    when [:patch, "v1/appStoreVersions/version"]
      raise "Only the build of a version may change" if data.key?("attributes") || data["relationships"].keys != ["build"]

      world["chosen"] = true
      [200, { data: version }]
    when [:post, "v1/reviewSubmissions"]
      world["submission"] = { "state" => "READY_FOR_REVIEW", "items" => 0 }
      [201, { data: submission }]
    when [:post, "v1/reviewSubmissionItems"]
      raise "A version without a build" unless world["chosen"]

      world["submission"]["items"] = 1
      world["state"] = "READY_FOR_REVIEW"
      [201, { data: item }]
    when [:patch, "v1/reviewSubmissions/submission"]
      raise "Only sending is expected" unless data["attributes"] == { "submitted" => true } && world["submission"]["items"] == 1
      return refused if world["refusal"]

      world["state"] = world["submission"]["state"] = "WAITING_FOR_REVIEW"
      world.merge!(world["afterwards"])
      raise Faraday::ConnectionFailed, "The connection is gone" if world["lost"]

      [200, { data: submission }]
    else raise "Nothing stands in for #{method} #{path}"
    end
  end

  def version
    state = world["state"]
    if state == "WAITING_FOR_REVIEW" && world["late"].positive?
      world["late"] -= 1
      state = "READY_FOR_REVIEW"
    end
    attributes = { platform: "IOS", versionString: world["number"], appStoreState: state, appVersionState: state,
                   copyright: world["filled"] ? text("metadata", "copyright.txt") : nil, releaseType: world["release"], createdDate: "2027-01-02T10:00:00-08:00" }
    thing("appStoreVersions", "version", **attributes).merge(relationships: { build: { data: world["chosen"] ? { type: "builds", id: "build-3" } : nil } })
  end

  def builds(given)
    found = given["filter[preReleaseVersion.version]"] == VERSION ? world["builds"] : []
    found = found.select { |build| [nil, build["number"]].include?(given["filter[version]"]) }
    details = found.map do |build|
      thing("buildBetaDetails", "beta-#{build['number']}", internalBuildState: build.fetch("testing", "IN_BETA_TESTING"), externalBuildState: "BETA_APPROVED")
    end
    list(*found.map { |build| build(build["number"], **build.slice("expired", "processingState")) },
         included: details + [thing("preReleaseVersions", "train", version: VERSION, platform: "IOS")])
  end

  # Every build was an upload. "uploads" has more of them, with their state.
  def uploads(given)
    raise "Only the uploads of our version are expected" unless given["filter[cfBundleShortVersionString]"] == VERSION

    all = world["builds"].to_h { |build| [build["number"], "COMPLETE"] }.merge(world["uploads"])
    list(*all.map { |number, state| thing("buildUploads", "upload-#{number}", cfBundleVersion: number, cfBundleShortVersionString: VERSION, state: { state: state }) })
  end

  def build(number, **changes)
    links = { preReleaseVersion: { data: { type: "preReleaseVersions", id: "train" } }, buildBetaDetail: { data: { type: "buildBetaDetails", id: "beta-#{number}" } } }
    attributes = { version: number, processingState: "VALID", expired: false, usesNonExemptEncryption: false }.merge(changes.transform_keys(&:to_sym))
    thing("builds", "build-#{number}", **attributes).merge(relationships: links)
  end

  def texts(**names) = names.transform_values { |name| world["filled"] ? text("metadata", "en-GB", "#{name}.txt") : nil }

  def screenshots
    types = { "iphone-large" => "APP_IPHONE_67", "iphone-medium" => "APP_IPHONE_61", "ipad" => "APP_IPAD_PRO_3GEN_129" }
    pictures = types.keys.to_h { |set| [set, Dir.glob(File.join(FASTLANE, "screenshots", "en-GB", "#{set}-*")).sort] }
    sets = types.map do |set, type|
      links = pictures[set].map { |path| { type: "appScreenshots", id: File.basename(path) } }
      thing("appScreenshotSets", set, screenshotDisplayType: type).merge(relationships: { appScreenshots: { data: links } })
    end
    files = pictures.values.flatten.map do |path|
      thing("appScreenshots", File.basename(path), sourceFileChecksum: Digest::MD5.file(path).hexdigest, assetDeliveryState: { state: "COMPLETE" })
    end
    list(*sets, included: files)
  end

  def info
    ids = { primaryCategory: "GAMES", primarySubcategoryOne: "GAMES_BOARD", primarySubcategoryTwo: "GAMES_STRATEGY", secondaryCategory: "EDUCATION" }
    links = ids.transform_values { |id| { data: world["filled"] ? { type: "appCategories", id: id } : nil } }
    state = %w[PREPARE_FOR_SUBMISSION WAITING_FOR_REVIEW IN_REVIEW READY_FOR_DISTRIBUTION].include?(world["state"]) ? world["state"] : "PENDING_RELEASE"
    list(thing("appInfos", "info", state: state, appStoreAgeRating: world["filled"] ? "FOUR_PLUS" : nil).merge(relationships: links),
         included: ids.values.map { |id| thing("appCategories", id) })
  end

  # Apple answers with a schedule before there is a price.
  def price_schedule
    links = { baseTerritory: { data: { type: "territories", id: "USA" } } }
    [200, { data: thing("appPriceSchedules", APP).merge(relationships: links), included: [thing("territories", "USA")] }]
  end

  def prices
    return gone("null") unless world["price"]

    links = { appPricePoint: { data: { type: "appPricePoints", id: "point" } }, territory: { data: { type: "territories", id: "USA" } } }
    list(thing("appPrices", "price", manual: true).merge(relationships: links),
         included: [thing("appPricePoints", "point", customerPrice: world["price"]), thing("territories", "USA")])
  end

  def countries
    rows = COUNTRIES.map do |id|
      thing("territoryAvailabilities", "in-#{id}", available: world["offered"].include?(id), contentStatuses: world["statuses"])
        .merge(relationships: { territory: { data: { type: "territories", id: id } } })
    end
    list(*rows, included: COUNTRIES.map { |id| thing("territories", id) })
  end

  def submission
    links = Array.new(world["submission"]["items"]) { { type: "reviewSubmissionItems", id: "item" } }
    thing("reviewSubmissions", "submission", platform: "IOS", state: world["submission"]["state"]).merge(relationships: { items: { data: links } })
  end

  def item
    links = { appStoreVersion: { data: { type: "appStoreVersions", id: "version" } } }
    thing("reviewSubmissionItems", "item", state: "READY_FOR_REVIEW").merge(relationships: links)
  end

  def thing(type, id, **attributes) = { type: type, id: id, attributes: attributes }
  def one(thing) = [200, { data: thing || nil }]
  def list(*things, included: []) = [200, { data: things, included: included, links: {}, meta: { paging: { total: things.size, limit: 200 } } }]

  def gone(type)
    [404, { errors: [{ status: "404", code: "NOT_FOUND", title: "The specified resource does not exist",
                       detail: "There is no resource of type '#{type}' with id '#{APP}'" }] }]
  end

  # In the form that fastlane shows in its source, at format_errors.
  def refused
    reason = { status: "409", code: "STATE_ERROR", title: world["refusal"] }
    [409, { errors: [{ status: "409", code: "STATE_ERROR", title: "The request cannot be fulfilled because of the state of another resource.",
                       detail: "Submit for review errors found.", meta: { associatedErrors: { "/v1/apps/#{APP}" => [reason] } } }] }]
  end
end

# The page changes behind the owner's back.
module Meanwhile
  def confirm(...) = super.tap { AppleStandIn.world.merge!(AppleStandIn.world["meanwhile"]) }
end
FastlaneCore::Shell.prepend(Meanwhile)

# Nobody has to wait for a stand-in.
module NoWaiting
  def sleep(time = nil) = super(time && [time, 0.01].min)
end
Object.prepend(NoWaiting)
Kernel.singleton_class.prepend(NoWaiting)

# Both, because fastlane's check of the texts names its adapter.
Faraday::Adapter.register_middleware(net_http: AppleStandIn, stand_in: AppleStandIn)
Faraday.default_adapter = :stand_in

require "fastlane/cli_tools_distributor"
Fastlane::CLIToolsDistributor.take_off
