require "../spec_helper_base"

private alias Action = Elasticsearch::Helpers::BulkAction
private alias Result = Elasticsearch::Helpers::BulkResult

# Stubs send_bulk, answering with a generated `_id` ("id-<n>") per document.
# `statuses` is consumed one array per request (default: all 201); a status of 0
# for the whole array makes the request raise. A request whose first document has
# a gate announces itself on `gated` and waits for the gate. Also records how many successful items each
# chunk kept. The mutex is for `-Dpreview_mt`.
private class CallbackIndexer < Elasticsearch::Helpers::BulkIndexer
  property statuses = [] of Array(Int32)
  property gates = {} of Int32 => Channel(Nil)
  getter gated = Channel(Int32).new(10)
  getter started = 0
  getter finished = 0
  getter kept = [] of Int32
  @mutex = Mutex.new

  protected def send_bulk(body : String) : {Int32, String}
    numbers = body.lines.compact_map { |l| JSON.parse(l)["n"]?.try(&.as_i) }
    codes = @mutex.synchronize do
      @started += 1
      @statuses.empty? ? Array.new(numbers.size, 201) : @statuses.shift
    end
    if gate = @gates[numbers.first]?
      @gated.send(numbers.first)
      gate.receive
    end
    @mutex.synchronize { @finished += 1 }
    raise Elasticsearch::ConnectionError.new("refused") if codes == [0]
    items = numbers.zip(codes).map { |n, s| %({"index":{"_id":"id-#{n}","status":#{s}}}) }
    {200, %({"items":[#{items.join(",")}]})}
  end

  protected def sleep_for(span : Time::Span) : Nil
  end

  private def deliver(chunk)
    delivery = super
    @mutex.synchronize { @kept << delivery.succeeded.size }
    delivery
  end
end

# Records every callback call, with the fiber it came from.
private class Calls
  getter ids = [] of {Int32, String}
  getter flushes = [] of {Int32, Int32}
  getter fibers = [] of Fiber

  def on_success
    ->(action : Action, item : JSON::Any) do
      @fibers << Fiber.current
      n = JSON.parse(action.source_json.not_nil!)["n"].as_i
      @ids << {n, item[action.op]["_id"].as_s}
    end
  end

  def on_flush
    ->(succeeded : Int32, failed : Int32) do
      @fibers << Fiber.current
      @flushes << {succeeded, failed}
    end
  end
end

private def indexer(**options)
  client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9250})
  CallbackIndexer.new(client, **options)
end

private def actions(n : Int32)
  Array.new(n) { |i| Action.new("index", "t", source: {"n" => i}) }
end

private def channel_of(n : Int32)
  channel = Channel(Action).new(n)
  actions(n).each { |a| channel.send(a) }
  channel.close
  channel
end

# Runs the block in a fiber; the calling fiber and its result or exception arrive
# on the channel.
private def in_fiber(&block : -> Result)
  done = Channel({Fiber, Result | Exception}).new(1)
  spawn do
    outcome = begin
      block.call
    rescue ex
      ex
    end
    done.send({Fiber.current, outcome})
  end
  done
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

describe "Elasticsearch::Helpers::BulkIndexer callbacks" do
  {1, 3}.each do |concurrency|
    {"run", "consume"}.each do |method|
      it "calls them from the caller of #{method} (concurrency: #{concurrency})" do
        calls = Calls.new
        bulk = indexer(chunk_size: 2, concurrency: concurrency,
          on_success: calls.on_success, on_flush: calls.on_flush)
        done = in_fiber do
          method == "run" ? bulk.run(actions(5)) : bulk.consume(channel_of(5))
        end
        caller, result = take(done)
        result.as(Result).success_count.should eq 5
        calls.ids.sort.should eq (0...5).map { |n| {n, "id-#{n}"} }
        calls.flushes.size.should eq 3
        calls.flushes.last.should eq({5, 0})
        calls.fibers.size.should eq 8
        calls.fibers.uniq.should eq [caller]
      end
    end
  end

  it "reports an item retried after a 429 once, and flushes after the retries" do
    calls = Calls.new
    bulk = indexer(chunk_size: 3, max_retries: 2, raise_on_error: false,
      on_success: calls.on_success, on_flush: calls.on_flush)
    bulk.statuses = [[201, 429, 400], [429], [201]]
    bulk.run(actions(3))
    calls.ids.should eq [{0, "id-0"}, {1, "id-1"}]
    calls.flushes.should eq [{2, 1}]
  end

  it "reports running counts, with failed items left out of on_success" do
    calls = Calls.new
    bulk = indexer(chunk_size: 2, raise_on_error: false,
      on_success: calls.on_success, on_flush: calls.on_flush)
    bulk.statuses = [[201, 400], [429, 201]]
    bulk.run(actions(4))
    calls.ids.map(&.first).should eq [0, 3]
    calls.flushes.should eq [{1, 1}, {2, 2}]
  end

  it "calls them for the chunk whose failed item raises" do
    calls = Calls.new
    bulk = indexer(on_success: calls.on_success, on_flush: calls.on_flush)
    bulk.statuses = [[201, 400]]
    expect_raises(Elasticsearch::Helpers::BulkIndexError) { bulk.run(actions(2)) }
    calls.ids.should eq [{0, "id-0"}]
    calls.flushes.should eq [{1, 1}]
  end

  it "reports items accepted before a failed retry, without on_flush" do
    calls = Calls.new
    bulk = indexer(max_retries: 1, on_success: calls.on_success, on_flush: calls.on_flush)
    bulk.statuses = [[201, 429], [0]]
    expect_raises(Elasticsearch::ConnectionError) { bulk.run(actions(2)) }
    calls.ids.should eq [{0, "id-0"}]
    calls.flushes.should be_empty
  end

  {"on_success", "on_flush"}.each do |name|
    {1, 3}.each do |concurrency|
      it "stops the run when #{name} raises (concurrency: #{concurrency})" do
        error = ArgumentError.new("from callback")
        count = 0
        raising = -> { count += 1; raise error }
        bulk = if name == "on_success"
                 indexer(chunk_size: 2, concurrency: concurrency,
                   on_success: ->(_a : Action, _i : JSON::Any) { raising.call })
               else
                 indexer(chunk_size: 2, concurrency: concurrency,
                   on_flush: ->(_s : Int32, _f : Int32) { raising.call })
               end
        _, outcome = take(in_fiber { bulk.run(actions(20)) })
        outcome.as(Exception).should be(error)
        count.should eq 1
        bulk.started.should be <= concurrency
        bulk.finished.should eq bulk.started
      end
    end
  end

  {"run", "consume"}.each do |method|
    it "waits for the chunks in flight when a callback raises in #{method}" do
      error = ArgumentError.new("from callback")
      flushes = 0
      bulk = indexer(chunk_size: 1, concurrency: 3,
        on_flush: ->(_s : Int32, _f : Int32) { flushes += 1; raise error })
      gates = Array.new(3) { Channel(Nil).new }
      gates.each_with_index { |gate, i| bulk.gates[i] = gate }
      done = in_fiber do
        method == "run" ? bulk.run(actions(20)) : bulk.consume(channel_of(20))
      end
      3.times { take(bulk.gated) } # all three are in flight
      gates[1].send(nil)
      assert_quiet(done)
      gates[0].send(nil)
      gates[2].send(nil)
      take(done)[1].as(Exception).should be(error)
      flushes.should eq 1
      bulk.started.should eq 3
      bulk.finished.should eq 3
    end
  end

  it "raises the callback's exception over a failed item in the same chunk" do
    bulk = indexer(on_flush: ->(_s : Int32, _f : Int32) { raise ArgumentError.new("from callback") })
    bulk.statuses = [[400]]
    expect_raises(ArgumentError, "from callback") { bulk.run(actions(1)) }
  end

  it "keeps successful items only when on_success is set" do
    without = indexer(chunk_size: 2, on_flush: ->(_s : Int32, _f : Int32) { })
    without.run(actions(4)).success_count.should eq 4
    without.kept.should eq [0, 0]

    keeping = indexer(chunk_size: 2, on_success: ->(_a : Action, _i : JSON::Any) { })
    keeping.run(actions(4))
    keeping.kept.should eq [2, 2]
  end
end
