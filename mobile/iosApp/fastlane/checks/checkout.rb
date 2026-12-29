require "open3"

# The commit that is released: what would go into the app, whether the source is public, and its tag.
class Checkout
  BRANCHES = %w[develop master].freeze

  # The commit when this was made.
  attr_reader :commit

  # @param app [String] the folder that Xcode puts into the app, whole
  def initialize(repository, app:)
    @repository = repository
    @app = app
    @commit = git("rev-parse", "HEAD")
  end

  def problems
    found = []
    found << "Releases come from #{BRANCHES.join(' or ')}, and this is #{branch.empty? ? 'no branch' : branch}." unless BRANCHES.include?(branch)
    found += uncommitted_problems
    # Also files that git ignores.
    strays = git("ls-files", "--others", "--", @app).lines(chomp: true).reject { |file| file.end_with?(".DS_Store") }
    found + strays.map { |file| "#{file} is not in git but would be in the app." }
  end

  # Whether something changed while the app was built. The tag would then not say what is in it.
  def problems_since_the_start
    return problems if git("rev-parse", "HEAD") == commit

    ["Another commit was checked out during the build. Run this again."]
  end

  # The source has to be public before anybody gets the app.
  def unpublished_problems
    _, error = try("fetch", "--quiet", "origin", branch)
    return ["git could not get #{branch} from GitHub: #{error}"] if error

    git("rev-parse", "FETCH_HEAD") == commit ? [] : ["This is not the same commit as #{branch} on GitHub. Pull or push first."]
  end

  # Whether the tag can be made after the upload, when it is too late to stop.
  def tag_problems(tag)
    there, error = try("ls-remote", "origin", "refs/tags/#{tag}")
    return ["git could not ask GitHub for the tag #{tag}: #{error}"] if error
    unless there.empty? && git("tag", "--list", tag).empty?
      return ["#{tag} is released already: there is a tag, #{there.empty? ? 'only on this Mac' : 'on GitHub'}. Raise MARKETING_VERSION in Config.xcconfig."]
    end

    _, error = try(*push(tag, "--dry-run"))
    error ? ["The tag could not be pushed after the upload: #{error}"] : []
  end

  # Never raises, because the upload is done by then and the lane has to say so.
  #
  # @return [String, nil] what went wrong
  def push_tag(tag)
    try(*push(tag)).last
  rescue StandardError, Interrupt => e
    "it was stopped (#{e.class})"
  end

  # Whether this is the public source of a version that was uploaded before, as the App Store needs it: the commit with
  # its tag, in master, and nothing else.
  def submission_problems(tag)
    # A tag with a message of its own has the commit in a second line.
    there, error = try("ls-remote", "origin", "refs/tags/#{tag}", "refs/tags/#{tag}^{}")
    return ["git could not ask GitHub for the tag #{tag}: #{error}"] if error
    return uncommitted_problems + ["GitHub has no tag #{tag}. Only a version that beta has uploaded can go to the App Store."] if there.empty?

    tagged = there.lines.last.split.first
    found = uncommitted_problems
    found << "This is not the commit of #{tag}. Run: git fetch --tags --force && git checkout #{tag}" if git("rev-parse", "HEAD") != tagged
    _, error = try("fetch", "--quiet", "origin", "master")
    return found + ["git could not get master from GitHub: #{error}"] if error

    # Also fails when git does not know the commit, which is then not in master either.
    _, error = try("merge-base", "--is-ancestor", tagged, "FETCH_HEAD")
    error ? found + ["#{tag} is not in master on GitHub. Merge develop into master first, with a merge commit."] : found
  end

  # What push_tag does, for a person to type. It works however far push_tag came.
  def tag_command(tag) = "git #{push(tag).join(' ')}"

  private

  def branch = git("branch", "--show-current")

  def uncommitted_problems
    git("status", "--porcelain").empty? ? [] : ["There are changes that are not committed. A release is exactly what is in a commit."]
  end

  def push(tag, *options) = ["push", *options, "origin", "#{commit}:refs/tags/#{tag}"]

  def git(*arguments)
    output, error = try(*arguments)
    raise "git #{arguments.first} failed: #{error}" if error

    output
  end

  # @return [Array] what git said, and what went wrong or nil
  def try(*arguments)
    output, error, status = Open3.capture3("git", "-C", @repository, *arguments)
    [output.strip, (error.strip unless status.success?)]
  end
end
