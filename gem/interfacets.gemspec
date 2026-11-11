# frozen_string_literal: true

require_relative("lib/interfacets/version")

Gem::Specification.new do |spec|
  spec.name = "interfacets"
  spec.version = Interfacets::VERSION
  spec.authors = ["Pete Kinnecom"]
  spec.email = ["git@k7u7.com"]

  spec.summary = "Use ruby in the browser to build your frontend"
  spec.homepage = "https://github.com/petekinnecom/interfacets"
  spec.license = "WTFPL"
  spec.required_ruby_version = ">= 3.2.0" # rubocop:disable Gemspec/RequiredRubyVersion

  spec.metadata["allowed_push_host"] = "https://rubygems.org"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/petekinnecom/interfacets"
  # spec.metadata["changelog_uri"] = "TODO: Put your gem's CHANGELOG.md URL here."

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  gemspec = File.basename(__FILE__)
  spec.files = Dir.chdir(__dir__) {
    files = `git ls-files -z 2>/dev/null`.split("\x0")
    files = Dir.glob("**/*").reject { |f| File.directory?(f) } if files.empty?
    files.reject do |f|
      (f == gemspec) ||
        (f == "Rakefile") ||
        f.start_with?(
          "bin/",
          "test/",
          "spec/",
          "features/",
          ".git",
          ".tmp",
          ".rubocop",

          "appveyor",
          "Gemfile"
        ) ||
        f.split("/").include?("node_modules") ||
        f.split("/").include?("scratch") ||
        f.end_with?(".gem")
    end
  }
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  spec.add_dependency("activesupport", ">= 7.0")
  spec.add_dependency("json_schemer", ">= 2.0")
  spec.add_dependency("ostruct")
  spec.add_dependency("zeitwerk", ">= 2.5")
  spec.metadata["rubygems_mfa_required"] = "true"
end
