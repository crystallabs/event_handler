require "./spec_helper"

EventHandler.event DispatchBase, x : Int32

class DispatchDerived < DispatchBase
end

class DispatchEmitter
  include EventHandler
end

# Runs *block* in a fiber until it waits on *type*, emits a base and then a
# derived event, and returns the event the block received.
private def waited_event(&block : DispatchEmitter -> DispatchBase)
  c = DispatchEmitter.new
  done = Channel(DispatchBase).new(1)
  spawn { done.send block.call(c) }
  until c.has_handlers?(DispatchBase) || c.has_handlers?(DispatchDerived)
    sleep 1.millisecond
  end
  c.emit DispatchBase, 1
  c.emit DispatchDerived, 2
  done.receive
end

# Every per-type method is an overload on the event class, and an event class
# matches the overloads of its ancestors too: each must pick its own.
describe "methods given an event subclass" do
  it "emit and emit_rescued run the subclass' handlers only" do
    c = DispatchEmitter.new
    seen = [] of String
    c.on(DispatchBase) { seen << "base" }
    c.on(DispatchDerived) { seen << "derived" }
    c.emit DispatchDerived, 1
    c.emit DispatchDerived.new(1)
    c.emit_rescued DispatchDerived, 1
    c.emit_rescued DispatchDerived, DispatchDerived.new(1)
    seen.should eq ["derived"] * 4
  end

  it "wait waits for the subclass" do
    handler = DispatchDerived::Handler.new { }
    waited_event(&.wait(DispatchDerived)).should be_a DispatchDerived
    waited_event { |emitter| emitter.wait(DispatchDerived) { } }.should be_a DispatchDerived
    waited_event(&.wait(DispatchDerived, handler)).should be_a DispatchDerived
    waited_event(&.wait(DispatchDerived, nil)).should be_a DispatchDerived
  end

  it "on, once, handlers and off act on the subclass" do
    c = DispatchEmitter.new
    handler = DispatchDerived::Handler.new { }
    wrapper = DispatchDerived::Wrapper.new { }
    c.on(DispatchDerived, handler)
    c.once(DispatchDerived, handler)
    c.on(DispatchDerived, wrapper)
    c.on(DispatchDerived, DispatchDerived::Channel.new)
    c.once(DispatchDerived, DispatchDerived::Channel.new)
    c.handlers(DispatchDerived).size.should eq 5
    c.has_handlers?(DispatchBase).should be_false

    c.on(DispatchBase) { }
    c.off(DispatchDerived, handler)
    c.off(DispatchDerived, handler.hash)
    c.off(DispatchDerived, wrapper)
    c.off(DispatchDerived, at: 0)
    c.handlers(DispatchDerived).size.should eq 1
    c.off(DispatchDerived)
    c.has_handlers?(DispatchDerived).should be_false
    c.handlers(DispatchBase).size.should eq 1
  end
end
