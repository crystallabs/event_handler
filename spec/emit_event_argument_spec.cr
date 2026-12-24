require "./spec_helper"

EventHandler.event EventArgInner, x : Int32
EventHandler.event EventArgOuter, inner : ::EventHandler::Event
EventHandler.event EventArgOther, x : Int32

class EventArgDerived < EventArgOuter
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

  it "still refuses an event the type cannot be built from" do
    c = EventArgEmitter.new
    expect_raises(ArgumentError, "Cannot emit EventArgInner as EventArgOther") do
      c.emit EventArgOther, EventArgInner.new(1)
    end
  end
end
