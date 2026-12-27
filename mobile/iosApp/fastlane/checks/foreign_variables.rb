# Variables that would change a release behind our back, such as those of another project.
module ForeignVariables
  # Those that fastlane, or Xcode, reads without listing them among the options of an action. Settings in the file
  # that XCODE_XCCONFIG_FILE names win over all others: the team, the app id and the build number.
  UNLISTED = /\A(APP_IDENTIFIER|XCODE_XCCONFIG_FILE|(DELIVER|FASTLANE_(APPLE|ITC|ITUNES|PASSWORD|SESSION|TEAM|USER)|GYM|ITMSTRANSPORTER|PILOT|SPACESHIP|TESTFLIGHT)(_.*)?)\z/

  # @param options [Array<String>] the variables that belong to the options of the actions we use
  def self.problems(options, environment = ENV)
    environment.keys.select { |name| options.include?(name) || name.match?(UNLISTED) }.sort.map do |name|
      "The variable #{name} is set, and fastlane or Xcode would follow it. Run: unset #{name}. If it comes back, it is in a .env file."
    end
  end
end
