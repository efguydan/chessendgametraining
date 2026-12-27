require "open3"

# What only the owner has: the Apple team and the key for App Store Connect. They are in a file outside the
# repository, because the repository is public.
class OwnerSettings
  PATH = File.expand_path(ENV.fetch("ENDGAMES_RELEASE_SETTINGS", "~/.config/chess-endgames/release.conf"))

  FIELDS = {
    "team_id" => ["the id of the personal Apple team, ten letters and digits", /\A[A-Z0-9]{10}\z/],
    "api_key_id" => ["the id of the App Store Connect API key, ten letters and digits", /\A[A-Z0-9]{10}\z/],
    "api_issuer_id" => ["the issuer id, shown above the list of keys", /\A\h{8}(-\h{4}){3}-\h{12}\z/],
    "api_key_file" => ["where the key file is, such as ~/.appstoreconnect/private_keys/AuthKey_ABCDE12345.p8", /\.p8\z/]
  }.freeze

  attr_reader :path

  # @param repository [String] the root of the repository, which must hold nothing of this
  def initialize(repository:, path: PATH)
    @path = path
    @repository = File.realpath(repository)
    @values = File.exist?(path) ? parse(File.read(path)) : {}
  end

  def team_id = @values["team_id"]
  def api_key_id = @values["api_key_id"]
  def api_issuer_id = @values["api_issuer_id"]
  def api_key_file = File.expand_path(@values["api_key_file"])

  # Everything that is missing or wrong, in plain words. Never repeats a value, because logs get shared.
  def problems
    return [missing_file] unless File.exist?(path)

    found = private_file_problems(path, "The settings file")
    FIELDS.each do |name, (meaning, pattern)|
      value = @values[name].to_s
      if value.empty?
        found << "#{name} is missing in #{path}. It is #{meaning}."
      elsif !value.match?(pattern)
        found << "#{name} in #{path} does not look right. It is #{meaning}."
      end
    end
    found + key_file_problems + leaks
  end

  private

  def parse(text)
    text.each_line.filter_map { |line| line.match(/\A\s*(\w+)\s*=\s*(.*?)\s*\z/)&.captures }.to_h
  end

  def missing_file
    <<~TEXT.strip
      There is no settings file. Make #{path} with these lines, and run chmod 600 on it:
      #{FIELDS.map { |name, (meaning, _)| "    #{name} = #{meaning}" }.join("\n")}
    TEXT
  end

  def key_file_problems
    return [] if @values["api_key_file"].to_s.empty?
    return ["There is no key file where api_key_file says. Apple lets you download a key only once."] unless File.file?(api_key_file)

    private_file_problems(api_key_file, "The key file")
  end

  def private_file_problems(file, name)
    found = []
    found << "#{name} is inside the repository, which is public. Move it out." if File.realpath(file).start_with?("#{@repository}/")
    found << "Other users of this Mac can read #{name.downcase}. Run: chmod 600 '#{file}'" unless (File.stat(file).mode & 0o077).zero?
    found
  end

  # Xcode writes the team into the project when somebody chooses it there.
  def leaks
    [team_id, api_key_id, api_issuer_id].grep(/\A[\w-]{10,}\z/).flat_map do |value|
      files, = Open3.capture2("git", "-C", @repository, "grep", "--untracked", "-lF", "-e", value)
      files.lines.map { |file| "#{file.chomp} contains one of your private ids. Take it out before you commit." }
    end.uniq
  end
end
