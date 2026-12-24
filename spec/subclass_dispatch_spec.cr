require "./spec_helper"

EventHandler.event DispatchBase, x : Int32

class DispatchDerived < DispatchBase
end

class DispatchEmitter
  include EventHandler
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
