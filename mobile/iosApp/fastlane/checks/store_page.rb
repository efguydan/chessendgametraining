require "digest"
require "json"
require_relative "store_pictures"
require_relative "store_texts"

# What App Store Connect has for the App Store, against the files in this folder, and what is missing before a version
# can be submitted. StoreReader brings the facts, so this needs neither fastlane nor Apple.
class StorePage
  # The kind is :fine, :missing, or :look for what does not stop a submission.
  Row = Struct.new(:name, :words, :kind)

  # Lower versions are for TestFlight only.
  FIRST = "1.0.0"
  # https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-submission-statuses
  STATES = {
    "PREPARE_FOR_SUBMISSION" => ["being prepared", :open],
    "DEVELOPER_REJECTED" => ["taken back from the review", :open],
    "REJECTED" => ["rejected by Apple", :open],
    "METADATA_REJECTED" => ["rejected by Apple because of its page", :open],
    "INVALID_BINARY" => ["refused by Apple because of its build", :refused],
    "READY_FOR_REVIEW" => ["in a draft that was not sent", :draft],
    "WAITING_FOR_REVIEW" => ["waiting for Apple's review", :with_apple],
    "IN_REVIEW" => ["in Apple's review", :with_apple],
    "WAITING_FOR_EXPORT_COMPLIANCE" => ["waiting for Apple to look at its encryption", :with_apple],
    "ACCEPTED" => ["approved, but something else in the submission is not", :with_apple],
    "PENDING_DEVELOPER_RELEASE" => ["approved. Release it by hand, on its page in App Store Connect", :with_apple],
    "PENDING_APPLE_RELEASE" => ["approved, and Apple releases it with a new system", :with_apple],
    "PROCESSING_FOR_DISTRIBUTION" => ["released, and will be in the App Store within a day", :with_apple],
    "READY_FOR_DISTRIBUTION" => ["in the App Store", :released],
    "REPLACED_WITH_NEW_VERSION" => ["replaced by a newer version in the App Store", :released]
  }.freeze
  SUBMISSIONS = {
    "UNRESOLVED_ISSUES" => "Apple has objections to the last one. Answer or cancel it under App Review. Nothing else can be sent before.",
    "CANCELING" => "The last one is being cancelled. Try again in some minutes.",
    "READY_FOR_REVIEW" => "There is a draft with something in it. Send or delete it: App Review > Draft Submissions."
  }.freeze
  # Which of Apple's sets our sizes go to.
  PICTURE_SETS = { "iphone-large" => "APP_IPHONE_67", "iphone-medium" => "APP_IPHONE_61", "ipad" => "APP_IPAD_PRO_3GEN_129" }.freeze
  AGE = "FOUR_PLUS"
  # Both ask for a licence for games.
  NOT_OFFERED = { "CHN" => "China mainland", "VNM" => "Vietnam" }.freeze
  # Why the app cannot be had in a country, in Apple's words. Not CANNOT_SELL alone, which every country says until the
  # first release: https://developer.apple.com/forums/thread/840074
  BLOCKED = /\A(BRAZIL|CANNOT_SELL|ICP|MISSING|TRADER_STATUS|UNVERIFIED)_/
  # Those that no switch of the owner's changes.
  CLOSED = /\A(BRAZIL_|CANNOT_SELL_|ICP_|MISSING_GRN|UNVERIFIED_GRN)/
  HELP = "https://developer.apple.com/help/app-store-connect"
  # What Apple's API does not tell.
  BY_HAND = [
    "App Privacy: \"No, we do not collect data from this app\" has to be chosen, and published. " \
    "#{HELP}/manage-app-information/manage-app-privacy",
    "Trader or not: Business > Agreements > Compliance > Digital Services Act. " \
    "#{HELP}/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements",
    "Digital goods and services: questions under App Information, if Apple shows them there. " \
    "#{HELP}/manage-app-information/complete-the-digital-goods-and-services-questionnaire"
  ].freeze

  # @param facts [Hash] what StoreReader read
  # @param version [String] ours
  # @param folder [String] the folder with metadata, screenshots, the age rating and the licence
  def initialize(facts, version:, folder:)
    @facts = facts
    @version = version
    @folder = folder
    @texts = StoreTexts.new(File.join(folder, "metadata"))
  end

  def ready = words(:fine)
  def remarks = words(:look)
  def problems = words(:missing)

  # Why nothing is left to send, or nil: Apple has our version, or has approved it.
  def settled
    "#{@version} is #{state.first}." if ours? && %i[with_apple released].include?(state.last)
  end

  # Whether nobody but the owner releases the version, and to everybody at once.
  def by_hand? = page[:release] == "MANUAL" && !page[:phased]

  # The number of the build that can be sent. The tag is always that of the newest upload, because beta uploads nothing
  # for a version that has its tag. So an older build will not do, whatever happened to the newest.
  def build = (newest[:number] if usable_builds == [newest])

  private

  def words(kind) = rows.select { |row| row.kind == kind }.map { |row| "#{row.name}: #{row.words}" }

  def rows
    @rows ||= [
      version_row, build_row, submission_row, texts_row, pictures_row, categories_row, age_row, rights_row, copyright_row,
      price_row, countries_row, blocked_row, licence_row, contact_row, note_row, release_row
    ].compact
  end

  def fine(name, words) = Row.new(name, words, :fine)
  def look(name, words) = Row.new(name, words, :look)
  def missing(name, words) = Row.new(name, words, :missing)

  def page = @facts[:version] || {}
  def ours? = page[:number] == @version
  def state = STATES.fetch(page[:state], ["in a state that this lane does not know (#{page[:state]})", :unknown])

  def version_row
    has = page.empty? ? "App Store Connect has none" : "App Store Connect has #{page[:number]}, #{state.first}"
    if Gem::Version.new(@version) < Gem::Version.new(FIRST)
      missing("Version", "#{has}. Ours is #{@version}, and below #{FIRST} a version is for TestFlight only. Raise MARKETING_VERSION, and upload it with beta.")
    elsif !ours?
      way = state.last == :with_apple ? "Only one version can be with Apple at a time." : "Run store_texts, which gives the page our version."
      missing("Version", "#{has}, and not #{@version}. #{way}")
    elsif %i[refused draft unknown].include?(state.last)
      way = { refused: "Upload the next version.", draft: SUBMISSIONS["READY_FOR_REVIEW"], unknown: "Look at it in App Store Connect." }[state.last]
      missing("Version", "#{@version} is #{state.first}. #{way}")
    else
      fine("Version", "#{@version}, #{state.first}")
    end
  end

  def usable_builds = @facts[:builds].select { |build| build[:state] == "VALID" && !build[:expired] }
  def newest = @facts[:builds].max_by { |build| Gem::Version.new(build[:number]) }

  def build_row
    return missing("Build", "TestFlight has none of #{@version}. Run beta.") unless newest

    name = "#{@version} (#{newest[:number]})"
    usable = usable_builds
    if !usable.include?(newest)
      older = " The tag is that of (#{newest[:number]}), so (#{usable.first[:number]}) will not do." if usable.any?
      missing("Build", "#{name} cannot be sent: #{why_not(newest)}#{older}")
    elsif usable.size > 1
      numbers = usable.map { |build| build[:number] }.join(", ")
      missing("Build", "TestFlight has #{usable.size} of #{@version}: #{numbers}. The tag is that of the newest, (#{newest[:number]}). Expire the others in TestFlight.")
    elsif newest[:testers].empty? then missing("Build", "no tester has #{name}. Test it on TestFlight first.")
    else
      place = page[:build] == build ? "The version has it" : "submit gives it to the version"
      fine("Build", "#{name}, on TestFlight for testers #{newest[:testers].join(' and ')}. #{place}")
    end
  end

  def why_not(build)
    if build[:expired] then "it has expired. Upload the next version."
    elsif %w[PROCESSING COMPLETE].include?(build[:state]) then "Apple is still processing it. Try again in some minutes."
    else "Apple refused it. Upload the next version."
    end
  end

  def submission_row
    return if ours? && state.last == :draft # version_row says it

    # An empty draft is no problem. fastlane uses it.
    in_the_way = @facts[:submissions].reject { |submission| submission[:state] == "READY_FOR_REVIEW" && submission[:items].zero? }
    open = in_the_way.find { |submission| SUBMISSIONS.key?(submission[:state]) }
    missing("Submission", SUBMISSIONS[open[:state]]) if open
  end

  def texts_row
    theirs = @facts[:texts]
    needed = StoreTexts::LIMITS.keys + StoreTexts::ADDRESSES - StoreTexts::OPTIONAL
    # Apple asks what is new for every version but the first.
    needed << "release_notes" if @facts[:update]
    gone = needed.select { |name| theirs[name].to_s.strip.empty? }
    return missing("Texts", "#{gone.join(', ')} not there. Run store_texts.") if gone.any?

    others = (StoreTexts::LIMITS.keys + StoreTexts::ADDRESSES).reject { |name| same?(theirs[name], @texts[name]) }
    return fine("Texts", "as in the repository") if others.empty?

    look("Texts", "#{others.join(', ')} not as in the repository. Run store_texts, unless you want that.")
  end

  def pictures_row
    sets = PICTURE_SETS.transform_values { |type| @facts[:pictures].fetch(type, []) }
    short = sets.transform_values { |pictures| pictures.count { |picture| picture[:ready] } }.reject { |_, count| count == StorePictures::COUNT }
    if short.any?
      counts = short.map { |set, count| "#{set} has #{count} of #{StorePictures::COUNT}" }.join(", ")
      return missing("Screenshots", "#{counts}. Run store_pictures. Apple needs some minutes for them.")
    end

    # Apple keeps the checksum of the file that was sent.
    others = sets.reject { |set, pictures| pictures.map { |picture| picture[:checksum] } == our_checksums(set) }.keys
    counted = "#{sets.size} sets of #{StorePictures::COUNT}"
    return fine("Screenshots", "#{counted}, as in the repository") if others.empty?

    look("Screenshots", "#{counted}, but #{others.join(', ')} not as in the repository. Run store_pictures.")
  end

  def our_checksums(set)
    Dir.glob(File.join(@folder, "screenshots", StoreTexts::LANGUAGE, "#{set}-*")).sort.map { |path| Digest::MD5.file(path).hexdigest }
  end

  def categories_row
    theirs = @facts[:categories]
    return missing("Category", "not set. Run store_texts.") unless theirs["primary_category"]

    name = ->(id) { id.delete_prefix("GAMES_").capitalize }
    smaller = theirs.values_at("primary_first_sub_category", "primary_second_sub_category").compact.map(&name)
    text = [name.call(theirs["primary_category"]) + (smaller.empty? ? "" : " (#{smaller.join(', ')})"), *theirs["secondary_category"]&.then(&name)].join(", then ")
    ours = theirs.keys.to_h { |file| [file, plain(File.join("metadata", "#{file}.txt"))] }
    theirs == ours ? fine("Category", text) : look("Category", "#{text}, which is not as in the repository. Run store_texts.")
  end

  def age_row
    ours = JSON.parse(plain("age_rating.json"))
    theirs = @facts[:age][:answers]
    open = ours.keys.select { |question| theirs[question].nil? }
    return missing("Age rating", "#{open.size} of #{ours.size} questions have no answer. Run store_texts.") if open.any?

    others = ours.keys.reject { |question| theirs[question] == ours[question] }
    return look("Age rating", "#{others.join(', ')} not as in age_rating.json. Run store_texts.") if others.any?

    rating = @facts[:age][:rating]
    return fine("Age rating", "4+") if rating == AGE

    result = rating ? "#{rating.downcase.tr('_', ' ')}, and we expect 4+" : "all answered, but Apple shows no result yet"
    look("Age rating", "#{result}. See App Information > Age Ratings.")
  end

  def rights_row
    where = "App Information > Content Rights: yes, with the rights to it."
    case @facts[:rights]
    when nil then missing("Content rights", "not answered. #{where}")
    when "USES_THIRD_PARTY_CONTENT" then fine("Content rights", "the app has content of others, with the rights to it")
    else missing("Content rights", "the answer is that nothing in the app is from others, but Stockfish, the pieces and more are. #{where}")
    end
  end

  def copyright_row
    ours = plain("metadata", "copyright.txt")
    theirs = page[:copyright].to_s.strip
    if theirs.empty? then missing("Copyright", "not there. Run store_texts.")
    elsif theirs == ours then fine("Copyright", theirs)
    else look("Copyright", "\"#{theirs}\", and in the repository \"#{ours}\". Run store_texts.")
    end
  end

  def price_row
    where = "Pricing and Availability > Add Pricing: 0.00."
    if @facts[:prices].empty? then missing("Price", "not set. #{where}")
    elsif @facts[:prices].any?(&:positive?) then missing("Price", "not free everywhere, or not for ever. #{where}")
    else fine("Price", "free")
    end
  end

  def countries_row
    all_but = "all but #{NOT_OFFERED.values.join(' and ')}"
    return missing("Countries", "not chosen. Pricing and Availability > Set Up Availability: #{all_but}.") unless @facts[:countries]

    all = countries.map { |country| country[:id] }
    unknown = NOT_OFFERED.reject { |id, _| all.include?(id) }.values
    return missing("Countries", "Apple's list is not complete: #{unknown.join(' and ')} not in it. Try again, or look under Pricing and Availability.") if unknown.any?

    found = []
    found << "offered in #{NOT_OFFERED.slice(*offered).values.join(' and ')}, where a game needs a licence" if NOT_OFFERED.keys.intersect?(offered)
    left_out = all - offered - NOT_OFFERED.keys - closed
    found << "not offered in #{left_out.size > 10 ? "#{left_out.size} others" : left_out.join(', ')}" if left_out.any?
    found << "not offered anywhere" if offered.empty? && left_out.empty?
    return missing("Countries", "#{found.join(', and ')}. Change it under Pricing and Availability.") if found.any?

    later = @facts[:countries][:new] ? "Countries that Apple adds later are in" : "Countries that Apple adds later are not in"
    fine("Countries", "#{offered.size} of #{all.size}, #{all_but}#{" and #{closed.join(', ')}" if closed.any?}. #{later}")
  end

  def countries = @facts.dig(:countries, :list) || []
  def offered = countries.select { |country| country[:on] }.map { |country| country[:id] }
  # Where the app is off, and Apple has a reason of its own for that.
  def closed = countries.select { |country| !country[:on] && country[:statuses].grep(CLOSED).any? }.map { |country| country[:id] } - NOT_OFFERED.keys

  def blocked_row
    found = countries.select { |country| offered.include?(country[:id]) || closed.include?(country[:id]) }.flat_map { |country| country[:statuses].grep(BLOCKED) }.tally
    return if found.empty?

    reports = found.map { |status, count| "\"#{status.downcase.tr('_', ' ')}\" for #{count}" }.join(", ")
    look("Countries", "Apple reports #{reports}. See Pricing and Availability > App Availability.")
  end

  # The text has the owner's contact in it, so nothing of it is ever shown.
  def licence_row
    where = "App Information > License Agreement: the text of licence_agreement.txt with your contact, for all countries."
    licence = @facts[:licence]
    return missing("Licence", "Apple's standard one, which contradicts the GPL. #{where}") unless licence

    ours, placeholder = split_licence(plain("licence_agreement.txt"))
    theirs, contact = split_licence(licence[:text])
    return missing("Licence", "our own, but without your contact at its end. #{where}") if contact.empty? || contact == placeholder

    return missing("Licence", "our own, but whether it is for all countries shows only when those for the app are chosen.") if offered.empty?

    without = offered - licence[:countries]
    return missing("Licence", "our own, but not for #{without.size} of the countries. #{where}") if without.any?

    return look("Licence", "our own, but above the contact not as in licence_agreement.txt.") unless same?(theirs, ours)

    fine("Licence", "our own, with a contact, wherever the app is offered")
  end

  def split_licence(text)
    above, contact = text.to_s.split(/^7\. Contact\s*$/, 2)
    [above, contact.to_s.strip]
  end

  def contact_row
    where = "Type it in on the version's page, under App Review Information."
    contact = @facts[:contact]
    return missing("Contact for App Review", "missing. #{where}") unless contact

    gone = contact[:set].reject { |_, set| set }.keys
    if gone.any? then missing("Contact for App Review", "#{gone.join(', ')} missing. #{where}")
    elsif contact[:sign_in] then missing("Contact for App Review", "set, but with a sign-in, which the app does not have. Run store_texts, which turns that off.")
    else fine("Contact for App Review", "set")
    end
  end

  def note_row
    return unless @facts[:contact]

    ours = plain("metadata", "review_information", "notes.txt")
    return fine("Note for App Review", "as in the repository") if same?(@facts[:contact][:note], ours)

    look("Note for App Review", "not as in the repository. Run store_texts.")
  end

  def release_row
    if by_hand? then fine("Release", "by hand, after Apple's approval, and to everybody at once")
    elsif page[:phased] then missing("Release", "in phases. Turn Phased Release off on the version's page.")
    else missing("Release", "Apple would release it by itself after the review. Run store_texts, which sets it to by hand.")
    end
  end

  def plain(*path) = File.read(File.join(@folder, *path), encoding: "UTF-8").strip

  # Apple may change spaces and line breaks.
  def same?(one, other) = one.to_s.split == other.to_s.split
end
