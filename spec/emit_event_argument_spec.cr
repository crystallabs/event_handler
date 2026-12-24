require "./spec_helper"

EventHandler.event EventArgInner, x : Int32
EventHandler.event EventArgOuter, inner : ::EventHandler::Event
EventHandler.event EventArgOther, x : Int32

class EventArgDerived < EventArgOuter
end

# Accepts less than its instance variable would.
class EventArgNarrow < EventHandler::Event
  getter inner : EventHandler::Event?

  def initialize(@inner : EventArgInner)
  end
end

# Converts its argument.
class EventArgConverting < EventHandler::Event
  getter inner : String

  def initialize(inner : EventHandler::Event)
    @inner = inner.class.name
  end
end

class EventArgEmitter
  include EventHandler
end

describe "emit(type, *args) with an event as the only argument" do
  it "builds the event from it" do
    c = EventArgEmitter.new
    seen = [] of EventHandler::Event
    c.on(EventArgOuter) { |e| seen << e.inner }
    c.on(EventArgDerived) { |e| seen << e.inner }
    inner = EventArgInner.new(1)

    c.emit(EventArgOuter, inner).should be_nil
    c.emit(EventArgDerived, inner).should be_nil
    c.emit(EventArgOuter, inner.as(EventHandler::Event)).should be_nil
    seen.should eq [inner, inner, inner]
  end

  it "works for AnyEvent" do
    c = EventArgEmitter.new
    seen = [] of EventHandler::Event
    c.emit(EventHandler::AnyEvent, EventArgInner.new(1)).should be_nil
    c.on(EventHandler::AnyEvent) { |e| seen << e.event }
    inner = EventArgInner.new(1)
    c.emit EventHandler::AnyEvent, inner
    seen.should eq [inner]
  end

  it "goes by the constructor's parameter, not the instance variable" do
    c = EventArgEmitter.new
    seen = [] of String
    c.on(EventArgNarrow) { |e| seen << e.inner.class.name }
    c.on(EventArgConverting) { |e| seen << e.inner }
    c.emit EventArgNarrow, EventArgInner.new(1)
    c.emit EventArgConverting, EventArgOther.new(1)
    seen.should eq ["EventArgInner", "EventArgOther"]
    expect_raises(ArgumentError, "Cannot emit EventArgOther as EventArgNarrow") do
      c.emit EventArgNarrow, EventArgOther.new(1)
    end
  end

  it "still refuses an event the type cannot be built from" do
    c = EventArgEmitter.new
    expect_raises(ArgumentError, "Cannot emit EventArgInner as EventArgOther") do
      c.emit EventArgOther, EventArgInner.new(1)
    end
  end
end
