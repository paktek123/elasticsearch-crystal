# A book catalogue built on the public API of elasticsearch-crystal.
require "elasticsearch-crystal/elasticsearch/api"

struct Book
  include JSON::Serializable

  getter title : String
  getter author : String
  getter genre : String
  getter year : Int32
  getter price : Float64
  getter embedding : Array(Float64)?

  def initialize(@title, @author, @genre, @year, @price, @embedding = nil)
  end
end

class Catalog
  alias Q = Elasticsearch::DSL::Q
  alias A = Elasticsearch::DSL::A
  alias Search = Elasticsearch::DSL::Search

  MAPPINGS = {"properties" => {
    "title"     => {"type" => "text"},
    "author"    => {"type" => "keyword"},
    "genre"     => {"type" => "keyword"},
    "year"      => {"type" => "integer"},
    "price"     => {"type" => "double"},
    "embedding" => {"type" => "dense_vector", "dims" => 3, "index" => true, "similarity" => "cosine"},
  }}

  getter client : Elasticsearch::API::Client
  getter index : String

  def initialize(@client, @index)
  end

  def create(name = index)
    client.indices.create({:index => name, :body => {"mappings" => MAPPINGS}})
  end

  def import(books : Hash(String, Book))
    actions = books.map { |id, book| Elasticsearch::Helpers::BulkAction.new("index", id: id, source: book) }
    Elasticsearch::Helpers::BulkIndexer.new(client, index: index, chunk_size: 2, refresh: "true").run(actions)
  end

  def add(id : String, book : Book)
    client.index({:index => index, :id => id, :op_type => "create", :body => book, :refresh => "true"})
  end

  def find(id : String) : Book?
    client.get_as(Book, {:index => index, :id => id}).source
  rescue Elasticsearch::NotFoundError
    nil
  end

  def reprice(id : String, price : Float64)
    client.update({:index => index, :id => id, :body => {"doc" => {"price" => price}}, :refresh => "true"})
  end

  def remove(id : String)
    client.delete({:index => index, :id => id, :refresh => "true"})
  end

  def search(search : Search, from = index)
    client.search_as(Book, {:index => from, :body => search}).hits.hits
  end

  def titles(search : Search, from = index) : Array(String)
    search(search, from).compact_map(&.source.try(&.title))
  end

  def genre_prices
    body = Search.new.size(0).aggs("genres", A.terms("genre").aggs("price", A.avg("price")))
    response = client.search({:index => index, :body => body}).as(JSON::Any)
    response["aggregations"]["genres"]["buckets"].as_a.map do |bucket|
      {bucket["key"].as_s, bucket["price"]["value"].as_f}
    end.to_h
  end

  # Copies the catalogue into a new index and points `name` at it.
  def publish(target : String, name : String)
    create(target)
    result = Elasticsearch::Helpers.reindex(client, index, target, chunk_size: 2)
    client.indices.refresh({:index => target})
    client.indices.update_aliases({:body => {"actions" => [{"add" => {"index" => target, "alias" => name}}]}})
    result
  end
end
