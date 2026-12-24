require "./spec_helper"

EventHandler.event WaitProbe, x : Int32

class WaitEmitter
  include EventHandler
end

describe "EventHandler#wait" do
  it "receives an event emitted before it starts receiving" do
    c = WaitEmitter.new
    c.on(EventHandler::AddHandlerEvent) { |e| c.emit WaitProbe, 7 if e.event == WaitProbe }
    done = Channel(Int32).new(2)
    spawn do
      done.send c.wait(WaitProbe).x
      done.send c.wait(WaitProbe, nil).x
    end
    2.times do
      select
      when x = done.receive
        x.should eq 7
      when timeout(2.seconds)
        fail "wait deadlocked"
      end
    end
  end
end
