require "spec"
require "./dispatch"

module Elasticsearch::YamlRunner
  # Defines one example per YAML file of the `enabled` folders and files under
  # YAML_TESTS_DIR, run with `client`; files in `skip` are pending with their reason.
  def self.define_examples(client : Elasticsearch::API::Client, enabled : Array(String),
                           skip : Hash(String, String))
    root = ENV["YAML_TESTS_DIR"]? || raise "YAML_TESTS_DIR is not set; run `make yaml-tests` or `make yaml-tests-secured`"
    runner = Runner(Elasticsearch::API::Client).new(client, Dispatch::TABLE)

    enabled.each do |entry|
      path = File.join(root, entry)
      # Some entries exist on only one branch of the tests.
      next unless File.exists?(path)
      files = File.directory?(path) ? Dir.children(path).select(&.ends_with?(".yml")).sort!.map { |name| "#{entry}/#{name}" } : [entry]

      files.each do |file|
        if reason = skip[file]?
          pending "#{file} (#{reason})"
          next
        end

        it file do
          report = runner.run(File.join(root, file))
          report.skipped.try { |why| pending!(why) }
          errors = report.results.compact_map(&.error)
          fail(errors.join("\n")) unless errors.empty?
        end
      end
    end
  end
end
