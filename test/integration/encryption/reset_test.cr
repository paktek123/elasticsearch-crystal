require "../../spec_helper"

module Elasticsearch
  module Test
    class EncryptionResetTest
      include Spec

      context "Encryption: Reset: " do
        subject = Elasticsearch::Test.client

        # Never pass accept_data_loss here: it would destroy the cluster's encryption key.
        it "refuses to run without accept_data_loss" do
          skip_unless_es(">= 9.5")

          expect_raises(ArgumentError, "accept_data_loss") { subject.encryption.reset }
        end
      end
    end
  end
end
