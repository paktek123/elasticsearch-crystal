require "../../spec_helper"

private alias Q = Elasticsearch::DSL::Q
private alias A = Elasticsearch::DSL::A

describe Elasticsearch::DSL::Search do
  it "runs a built search" do
    client = Elasticsearch::Test.client
    index = "dsl_search_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "title" => {"type" => "text"},
        "genre" => {"type" => "keyword"},
        "year"  => {"type" => "integer"},
      }}}})
      [{"crystal guide", "tech", 2021}, {"crystal tales", "fiction", 2023},
       {"crystal cookbook", "food", 2022}, {"ruby guide", "tech", 2019}].each_with_index do |(title, genre, year), i|
        client.index({:index => index, :id => i.to_s, :body => {"title" => title, "genre" => genre, "year" => year}})
      end
      client.indices.refresh({:index => index})

      search = Elasticsearch::DSL::Search.new
        .query(Q.match("title", "crystal") | Q.term("genre", "tech"))
        .filter(Q.range("year", gte: 2020))
        .exclude(Q.ids(["2"]))
        .sort("-year")
        .source(["title"])
        .size(10)
        .aggs("genres", A.terms("genre").aggs("latest", A.max("year")))

      response = client.search({:index => index, :body => search}).as(JSON::Any)

      response["hits"]["hits"].as_a.map(&.["_source"]["title"].as_s).should eq ["crystal tales", "crystal guide"]
      buckets = response["aggregations"]["genres"]["buckets"].as_a
      buckets.map(&.["key"].as_s).sort.should eq ["fiction", "tech"]
      buckets.map(&.["latest"]["value"].as_f).sort.should eq [2021.0, 2023.0]
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end

  it "runs nested and function_score queries" do
    client = Elasticsearch::Test.client
    index = "dsl_query_helpers_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "likes"    => {"type" => "integer"},
        "comments" => {"type" => "nested", "properties" => {"author" => {"type" => "keyword"}, "stars" => {"type" => "integer"}}},
      }}}})
      # Only document 0 has ann's 5 stars in one comment; document 1 has them in two.
      [{1, [{"ann", 5}]}, {10, [{"ann", 1}, {"bob", 5}]}, {5, [{"ann", 4}]}].each_with_index do |(likes, comments), i|
        body = {"likes" => likes, "comments" => comments.map { |(author, stars)| {"author" => author, "stars" => stars} }}
        client.index({:index => index, :id => i.to_s, :body => body})
      end
      client.indices.refresh({:index => index})

      nested = Q.nested("comments", Q.term("comments.author", "ann") & Q.range("comments.stars", gte: 5))
      response = client.search({:index => index, :body => Elasticsearch::DSL::Search.new.query(nested)}).as(JSON::Any)
      response["hits"]["hits"].as_a.map(&.["_id"].as_s).should eq ["0"]

      scored = Q.function_score(Q.match_all,
        functions: [{field_value_factor: {field: "likes"}}], boost_mode: "replace")
      response = client.search({:index => index, :body => Elasticsearch::DSL::Search.new.query(scored)}).as(JSON::Any)
      response["hits"]["hits"].as_a.map(&.["_id"].as_s).should eq ["1", "2", "0"]
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end

  it "runs combined_fields and terms_set queries" do
    client = Elasticsearch::Test.client
    index = "dsl_terms_set_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "title"    => {"type" => "text"},
        "summary"  => {"type" => "text"},
        "tags"     => {"type" => "keyword"},
        "required" => {"type" => "integer"},
      }}}})
      [{"crystal", "guide", ["a", "b"], 2}, {"ruby", "guide", ["a"], 2}].each_with_index do |(title, summary, tags, required), i|
        body = {"title" => title, "summary" => summary, "tags" => tags, "required" => required}
        client.index({:index => index, :id => i.to_s, :body => body})
      end
      client.indices.refresh({:index => index})

      {
        Q.combined_fields("crystal guide", ["title", "summary"], operator: "and"),
        Q.terms_set("tags", ["a", "b"], minimum_should_match_field: "required"),
      }.each do |query|
        response = client.search({:index => index, :body => Elasticsearch::DSL::Search.new.query(query)}).as(JSON::Any)
        response["hits"]["hits"].as_a.map(&.["_id"].as_s).should eq ["0"]
      end
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end

  it "runs a kql query" do
    skip_unless_es(">= 9.0")
    client = Elasticsearch::Test.client
    index = "dsl_kql_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {"title" => {"type" => "text"}}}}})
      ["crystal guide", "ruby guide"].each_with_index do |title, i|
        client.index({:index => index, :id => i.to_s, :body => {"title" => title}})
      end
      client.indices.refresh({:index => index})

      search = Elasticsearch::DSL::Search.new.query(Q.kql("title: crystal"))
      response = client.search({:index => index, :body => search}).as(JSON::Any)
      response["hits"]["hits"].as_a.map(&.["_id"].as_s).should eq ["0"]
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end

  it "runs a dense_vector query" do
    skip_unless_es(">= 9.6")
    client = Elasticsearch::Test.client
    index = "dsl_dense_vector_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "vec" => {"type" => "dense_vector", "dims" => 3, "similarity" => "cosine"},
      }}}})
      [[1, 0, 0], [0, 1, 0], [9, 1, 0]].each_with_index do |vec, i|
        client.index({:index => index, :id => i.to_s, :body => {"vec" => vec}})
      end
      client.indices.refresh({:index => index})

      search = Elasticsearch::DSL::Search.new.query(Q.dense_vector("vec", [1, 0, 0]))
      response = client.search({:index => index, :body => search}).as(JSON::Any)
      response["hits"]["hits"].as_a.map(&.["_id"].as_s).should eq ["0", "2", "1"]
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end

  it "runs histogram, pipeline and composite aggregations" do
    client = Elasticsearch::Test.client
    index = "dsl_aggregation_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "genre" => {"type" => "keyword"},
        "year"  => {"type" => "integer"},
        "price" => {"type" => "integer"},
      }}}})
      [{"tech", 2021, 10}, {"tech", 2022, 20}, {"food", 2022, 5}].each_with_index do |(genre, year, price), i|
        client.index({:index => index, :id => i.to_s, :body => {"genre" => genre, "year" => year, "price" => price}})
      end
      client.indices.refresh({:index => index})

      per_year = A.histogram("year", interval: 1).aggs("sales", A.sum("price")).aggs("total", A.cumulative_sum("sales"))
      search = Elasticsearch::DSL::Search.new.size(0)
        .aggs("per_year", per_year)
        .aggs("best_year", A.max_bucket("per_year>sales"))
        .aggs("pairs", A.composite([{genre: A.terms("genre")}], size: 10))

      aggregations = client.search({:index => index, :body => search}).as(JSON::Any)["aggregations"]

      years = aggregations["per_year"]["buckets"].as_a
      years.map(&.["sales"]["value"].as_f).should eq [10.0, 25.0]
      years.map(&.["total"]["value"].as_f).should eq [10.0, 35.0]
      aggregations["best_year"]["value"].as_f.should eq 25.0
      pairs = aggregations["pairs"]["buckets"].as_a
      pairs.map(&.["key"]["genre"].as_s).should eq ["food", "tech"]
      pairs.map(&.["doc_count"].as_i).should eq [1, 2]
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end

  it "runs top_metrics inside multi_terms" do
    client = Elasticsearch::Test.client
    index = "dsl_multi_terms_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "genre"    => {"type" => "keyword"},
        "language" => {"type" => "keyword"},
        "year"     => {"type" => "integer"},
        "price"    => {"type" => "integer"},
      }}}})
      [{"tech", 2021, 10}, {"tech", 2023, 20}, {"food", 2022, 5}].each_with_index do |(genre, year, price), i|
        client.index({:index => index, :id => i.to_s, :body => {"genre" => genre, "year" => year, "price" => price}})
      end
      client.indices.refresh({:index => index})

      pairs = A.multi_terms(["genre", {field: "language", missing: "en"}])
        .aggs("latest", A.top_metrics("price", sort: {year: "desc"}))
      search = Elasticsearch::DSL::Search.new.size(0).aggs("pairs", pairs)

      response = client.search({:index => index, :body => search}).as(JSON::Any)
      buckets = response["aggregations"]["pairs"]["buckets"].as_a
      buckets.map(&.["key"].as_a.map(&.as_s)).should eq [["tech", "en"], ["food", "en"]]
      buckets.map(&.["latest"]["top"][0]["metrics"]["price"].as_i).should eq [20, 5]
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end

  if Elasticsearch::Test.es_version_at_least?(Elasticsearch::Test.client, 9, 6)
    it "returns a roaring_bitmap that bitmap_terms accepts" do
      client = Elasticsearch::Test.client
      index = "dsl_roaring_bitmap_test"
      client.indices.delete({:index => index, :ignore => 404})
      begin
        client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
          "product_id" => {"type" => "long"},
          "featured"   => {"type" => "boolean"},
        }}}})
        [{1, true}, {2, false}, {3, true}].each do |(id, featured)|
          client.index({:index => index, :id => id.to_s, :body => {"product_id" => id, "featured" => featured}})
        end
        client.indices.refresh({:index => index})

        search = Elasticsearch::DSL::Search.new.size(0)
          .query(Q.term("featured", true))
          .aggs("ids", A.roaring_bitmap("product_id"))
        response = client.search({:index => index, :body => search}).as(JSON::Any)
        bitmap = response["aggregations"]["ids"]["value"].as_s

        query = Q.raw("bitmap_terms", {field: "product_id", value: bitmap})
        response = client.search({:index => index, :body => Elasticsearch::DSL::Search.new.query(query)}).as(JSON::Any)
        response["hits"]["hits"].as_a.map(&.["_id"].as_s).sort.should eq ["1", "3"]
      ensure
        client.indices.delete({:index => index, :ignore => 404})
      end
    end
  else
    pending "returns a roaring_bitmap that bitmap_terms accepts (needs Elasticsearch 9.6+)" { }
  end

  it "highlights matches and pages with search_after" do
    client = Elasticsearch::Test.client
    index = "dsl_search_options_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "title" => {"type" => "text"},
        "year"  => {"type" => "integer"},
      }}}})
      [{"crystal guide", 2021}, {"crystal tales", 2023}, {"crystal cookbook", 2022}].each_with_index do |(title, year), i|
        client.index({:index => index, :id => i.to_s, :body => {"title" => title, "year" => year}})
      end
      client.indices.refresh({:index => index})

      search = Elasticsearch::DSL::Search.new
        .query(Q.match("title", "crystal"))
        .highlight("title", pre_tags: ["<b>"], post_tags: ["</b>"])
        .sort("-year")
        .size(2)

      first = client.search({:index => index, :body => search}).as(JSON::Any)["hits"]["hits"].as_a
      first.map(&.["_source"]["title"].as_s).should eq ["crystal tales", "crystal cookbook"]
      first.first["highlight"]["title"][0].as_s.should eq "<b>crystal</b> tales"

      after = search.search_after(first.last["sort"])
      second = client.search({:index => index, :body => after}).as(JSON::Any)["hits"]["hits"].as_a
      second.map(&.["_source"]["title"].as_s).should eq ["crystal guide"]
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end

  it "runs ip_range, geo_bounds and serial_diff aggregations" do
    client = Elasticsearch::Test.client
    index = "dsl_geo_ip_aggregation_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "ip"       => {"type" => "ip"},
        "location" => {"type" => "geo_point"},
        "year"     => {"type" => "integer"},
        "price"    => {"type" => "integer"},
      }}}})
      [{"10.0.0.1", "52.0,4.0", 2021, 10}, {"10.0.0.200", "48.0,2.0", 2022, 25},
       {"10.0.1.1", "50.0,3.0", 2023, 45}].each_with_index do |(ip, location, year, price), i|
        client.index({:index => index, :id => i.to_s, :body => {"ip" => ip, "location" => location, "year" => year, "price" => price}})
      end
      client.indices.refresh({:index => index})

      per_year = A.histogram("year", interval: 1).aggs("sales", A.sum("price")).aggs("change", A.serial_diff("sales", lag: 1))
      search = Elasticsearch::DSL::Search.new.size(0)
        .aggs("networks", A.ip_range("ip", [{mask: "10.0.0.0/24"}, {mask: "10.0.1.0/24"}]))
        .aggs("area", A.geo_bounds("location"))
        .aggs("per_year", per_year)

      aggregations = client.search({:index => index, :body => search}).as(JSON::Any)["aggregations"]

      aggregations["networks"]["buckets"].as_a.map(&.["doc_count"].as_i).should eq [2, 1]
      bounds = aggregations["area"]["bounds"]
      bounds["top_left"]["lat"].as_f.should be_close(52.0, 0.001)
      bounds["bottom_right"]["lon"].as_f.should be_close(4.0, 0.001)
      years = aggregations["per_year"]["buckets"].as_a
      years.compact_map(&.["change"]?.try(&.["value"].as_f)).should eq [15.0, 20.0]
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end
end
