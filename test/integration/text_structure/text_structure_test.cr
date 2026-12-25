require "../../spec_helper"

describe "Text structure" do
  client = Elasticsearch::Test.client
  messages = (1..5).map { |i| "2024-01-01T10:00:0#{i}Z INFO request #{i} served" }

  it "tests a grok pattern" do
    skip_unless_es(">= 8.13")
    response = client.text_structure.test_grok_pattern({:body => {
      "grok_pattern" => "Hello %{WORD:name}", "text" => ["Hello world", "goodbye"],
    }}).as(JSON::Any)
    response["matches"][0]["matched"].as_bool.should be_true
    response["matches"][0]["fields"]["name"][0]["match"].as_s.should eq "world"
    response["matches"][1]["matched"].as_bool.should be_false
  end

  it "finds the structure of messages" do
    skip_unless_es(">= 8.15")
    response = client.text_structure.find_message_structure({:body => {"messages" => messages}}).as(JSON::Any)
    response["format"].as_s.should eq "semi_structured_text"
    response["num_messages_analyzed"].as_i.should eq messages.size
  end

  it "finds the structure of raw delimited text" do
    response = client.text_structure.find_structure({:body => "name,age\nalice,30\nbob,41\ncarol,52\n",
                                                     :format => "delimited", :has_header_row => true}).as(JSON::Any)
    response["format"].as_s.should eq "delimited"
    response["column_names"].as_a.map(&.as_s).should eq ["name", "age"]
  end

  it "finds the structure of a field" do
    skip_unless_es(">= 8.15")
    index = "es-crystal-text-structure-index"
    messages.each_with_index do |message, i|
      client.index({:index => index, :type => "_doc", :id => i.to_s, :refresh => true, :body => {"message" => message}})
    end
    response = client.text_structure.find_field_structure({:index => index, :field => "message"}).as(JSON::Any)
    response["format"].as_s.should eq "semi_structured_text"
  end
end
