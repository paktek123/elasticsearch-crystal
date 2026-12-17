# Integration specs: shared helpers plus cluster hooks (wait before the suite, wipe after
# each spec). Offline specs must require spec_helper_base instead, so they never touch a cluster.
require "./spec_helper_base"

Spec.before_suite { Elasticsearch::Test.wait_for_cluster }
Spec.after_each { Elasticsearch::Test.wipe_cluster }
