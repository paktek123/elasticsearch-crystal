# Integration specs: shared helpers plus cluster hooks (wait before the suite, wipe after
# each spec). Offline specs must require spec_helper_base instead, so they never touch a cluster.
require "./spec_helper_base"

Spec.before_suite { Elasticsearch::Test.wait_for_cluster }
Spec.after_each { Elasticsearch::Test.wipe_cluster }

module Elasticsearch
  module Test
    # True when the cluster is at least `major.minor`. Called while the spec files
    # load, to choose between `it` and `pending`. Returns true when the cluster cannot
    # be reached, so that a missing cluster still fails loudly in the examples.
    def self.es_version_at_least?(client, major : Int32, minor : Int32) : Bool
      es_version?(">= #{major}.#{minor}")
    rescue Socket::ConnectError | IO::Error
      true
    end
  end
end
