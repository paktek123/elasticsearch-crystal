require "../spec_helper_base"

private alias Action = Elasticsearch::Helpers::BulkAction

# Stubs send_bulk. With `gated`, each request stays in flight until the spec
# answers it, so nothing depends on timing. The mutex is for `-Dpreview_mt`.
private class GatedIndexer < Elasticsearch::Helpers::BulkIndexer
  # A request in flight: its document ids and where to send the response.
  record Request, ids : Array(Int32), reply : Channel({Int32, Array(Int32)} | Exception)

  getter requests = Channel(Request).new(100)
  property gated = true
  getter started = 0
  getter finished = 0
  getter max_in_flight = 0
  getter sleeps = [] of Time::Span
  @mutex = Mutex.new

  protected def send_bulk(body : String) : {Int32, String}
    ids = body.lines.compact_map { |l| JSON.parse(l)["index"]?.try(&.["_id"].as_s.to_i) }
    @mutex.synchronize do
      @started += 1
      @max_in_flight = {@max_in_flight, @started - @finished}.max
    end
    reply = Channel({Int32, Array(Int32)} | Exception).new(1)
    reply.send({200, Array.new(ids.size, 200)}) unless @gated
    @requests.send(Request.new(ids, reply))
    answer = reply.receive
    @mutex.synchronize { @finished += 1 }
    raise answer if answer.is_a?(Exception)
    status, items = answer
    json = items.map { |s| %({"index":{"status":#{s}}}) }.join(",")
    {status, %({"items":[#{json}]})}
  end

  protected def sleep_for(span : Time::Span) : Nil
    @mutex.synchronize { @sleeps << span }
  end
end

private def indexer(**options)
  client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9250})
  GatedIndexer.new(client, **options)
end

private def actions(n : Int32)
  Array.new(n) { |i| Action.new("index", "t", i.to_s, {"n" => i}) }
end

# Receives, failing rather than hanging on a deadlock.
private def take(channel : Channel(T)) : T forall T
  select
  when value = channel.receive
    value
  when timeout(5.seconds)
    raise "nothing received within 5 seconds"
  end
end

private def assert_quiet(channel : Channel)
  select
  when channel.receive
    fail "unexpected message"
  when timeout(20.milliseconds)
  end
end

private def ok(request : GatedIndexer::Request)
  request.reply.send({200, Array.new(request.ids.size, 200)})
end

# Runs the block in a fiber; its result or exception arrives on the channel.
private def in_fiber(&block : -> Elasticsearch::Helpers::BulkResult)
  done = Channel(Elasticsearch::Helpers::BulkResult | Exception).new(1)
  spawn do
    outcome = begin
      block.call
    rescue ex
      ex
    end
    done.send(outcome)
  end
  done
end

describe "Elasticsearch::Helpers::BulkIndexer concurrency" do
  it "rejects a concurrency below 1" do
    [0, -1].each do |n|
      expect_raises(ArgumentError, "concurrency") { indexer(concurrency: n) }
    end
  end

  it "sends one chunk at a time, in order, by default" do
    bulk = indexer(chunk_size: 1)
    done = in_fiber { bulk.run(actions(3)) }
    3.times do |i|
      request = take(bulk.requests)
      request.ids.should eq [i]
      assert_quiet(bulk.requests)
      ok(request)
    end
    take(done).as(Elasticsearch::Helpers::BulkResult).success_count.should eq 3
    bulk.max_in_flight.should eq 1
  end

  it "keeps up to `concurrency` requests in flight and stops reading when busy" do
    bulk = indexer(chunk_size: 2, concurrency: 3)
    read = Atomic(Int32).new(0)
    source = actions(20)
    done = in_fiber { bulk.run(source.each.map { |a| read.add(1); a }) }
    held = Array.new(3) { take(bulk.requests) }
    assert_quiet(bulk.requests)
    # 3 chunks in flight, 1 waiting and the action that did not fit into it
    read.get.should eq 9
    ids = [] of Int32
    taken = held.size
    until held.empty?
      request = held.pop # answer the newest first: completion order differs
      ids.concat(request.ids)
      ok(request)
      next if taken == 10
      held << take(bulk.requests)
      taken += 1
    end
    result = take(done).as(Elasticsearch::Helpers::BulkResult)
    result.success_count.should eq 20
    result.errors.should be_empty
    ids.sort.should eq (0...20).to_a
    bulk.max_in_flight.should eq 3
  end

  it "counts every item once across many chunks" do
    bulk = indexer(chunk_size: 3, concurrency: 4)
    bulk.gated = false
    bulk.run(actions(100)).success_count.should eq 100
    bulk.started.should eq 34
    bulk.max_in_flight.should be <= 4
  end

  it "retries 429 items per chunk" do
    bulk = indexer(chunk_size: 2, concurrency: 2, max_retries: 2, initial_backoff: 1.second, raise_on_error: false)
    done = in_fiber { bulk.run(actions(4)) }
    first, second = take(bulk.requests), take(bulk.requests)
    first.reply.send({200, [200, 429]})
    retried = take(bulk.requests)
    retried.ids.should eq [first.ids[1]]
    second.reply.send({200, [400, 429]})
    other = take(bulk.requests)
    other.ids.should eq [second.ids[1]]
    ok(other)
    retried.reply.send({429, [] of Int32})
    again = take(bulk.requests)
    again.ids.should eq retried.ids
    ok(again)
    result = take(done).as(Elasticsearch::Helpers::BulkResult)
    result.success_count.should eq 3
    result.errors.size.should eq 1
    bulk.sleeps.sort.should eq [1.second, 1.second, 2.seconds]
  end

  it "stops sending after a failed item and raises once requests in flight finish" do
    bulk = indexer(chunk_size: 1, concurrency: 3)
    done = in_fiber { bulk.run(actions(20)) }
    held = Array.new(3) { take(bulk.requests) }
    held[1].reply.send({200, [400]})
    assert_quiet(done)
    assert_quiet(bulk.requests)
    ok(held[0])
    ok(held[2])
    error = take(done).as(Elasticsearch::Helpers::BulkIndexError)
    error.success_count.should eq 2
    error.errors.size.should eq 1
    bulk.started.should eq 3
    bulk.finished.should eq 3
  end

  {
    "BulkRequestError" => {500, [] of Int32},
    "connection error" => Elasticsearch::ConnectionError.new("refused"),
  }.each do |name, answer|
    it "raises a #{name} from one worker in the caller, even with raise_on_error false" do
      bulk = indexer(chunk_size: 1, concurrency: 3, raise_on_error: false)
      done = in_fiber { bulk.run(actions(20)) }
      held = Array.new(3) { take(bulk.requests) }
      held[2].reply.send(answer)
      assert_quiet(done)
      ok(held[0])
      ok(held[1])
      error = take(done).as(Exception)
      if answer.is_a?(Exception)
        error.should be(answer)
      else
        error.should be_a(Elasticsearch::Helpers::BulkRequestError)
      end
      bulk.started.should eq 3
      bulk.finished.should eq 3
    end
  end

  it "waits for requests in flight when reading the actions raises" do
    bulk = indexer(chunk_size: 1, concurrency: 3)
    source = (0..).each.map do |i|
      raise IO::Error.new("source failed") if i == 3
      Action.new("index", "t", i.to_s, {"n" => i})
    end
    done = in_fiber { bulk.run(source) }
    held = Array.new(2) { take(bulk.requests) }
    assert_quiet(done)
    # a failing request does not replace the error from the source
    held[0].reply.send(Elasticsearch::ConnectionError.new("refused"))
    ok(held[1])
    take(done).as(IO::Error).message.should eq "source failed"
    bulk.finished.should eq 2
  end

  [nil, 1.hour].each do |interval|
    it "raises from consume while the channel is idle (flush_interval: #{interval.inspect})" do
      bulk = indexer(chunk_size: 1, concurrency: 2, flush_interval: interval)
      channel = Channel(Action).new
      done = in_fiber { bulk.consume(channel) }
      actions(2).each { |a| channel.send(a) }
      take(bulk.requests).reply.send({200, [400]})
      take(done).should be_a(Elasticsearch::Helpers::BulkIndexError)
      bulk.finished.should eq 1
    end
  end

  it "consumes a channel with requests in flight, flushing on the interval" do
    bulk = indexer(chunk_size: 2, concurrency: 2, flush_interval: 10.milliseconds)
    channel = Channel(Action).new
    done = in_fiber { bulk.consume(channel) }
    actions(5).each { |a| channel.send(a) }
    held = [] of GatedIndexer::Request
    ids = [] of Int32
    while ids.size < 5
      request = take(bulk.requests)
      ids.concat(request.ids)
      held << request
      ok(held.shift) if held.size == 2
    end
    channel.close
    held.each { |r| ok(r) }
    take(done).as(Elasticsearch::Helpers::BulkResult).success_count.should eq 5
    ids.sort.should eq (0...5).to_a
    bulk.max_in_flight.should be <= 2
  end
end
