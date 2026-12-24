[![Linux CI](https://github.com/crystallabs/event_handler/workflows/Linux%20CI/badge.svg)](https://github.com/crystallabs/event_handler/actions?query=workflow%3A%22Linux+CI%22+event%3Apush+branch%3Amaster)
[![Version](https://img.shields.io/github/tag/crystallabs/event_handler.svg?maxAge=360)](https://github.com/crystallabs/event_handler/releases/latest)
[![License](https://img.shields.io/github/license/crystallabs/event_handler.svg)](https://github.com/crystallabs/event_handler/blob/master/LICENSE)

# EventHandler

EventHandler is a full-featured event library for Crystal.

It supports:

1. Defining events
1. Defining handlers that will run in response to events
1. Emitting (triggering) events

Each handler can run synchronously or asynchronously, run one or more
times, and be added at the beginning or end of queue, or into a specific position.

Subclassing events is also supported, as well as sending events through Channels
and blocking/waiting for events.

## Installation

Add the dependency to `shard.yml`:

```yaml
dependencies:
  event_handler:
    github: crystallabs/event_handler
    version: ~> 2.0
```

## Usage in a nutshell

Here is a basic example that defines and emits events. More detailed usage instructions are provided further below.

```crystal
require "event_handler"

# Define an event named ClickedEvent with two arguments
EventHandler.event ClickedEvent, x : Int32, y : Int32

class MyClass
  include EventHandler

  def initialize
    # Define a handler that will run in response to the event
    on(::ClickedEvent) do |e|
      puts "Clicked on position x=#{e.x}, y=#{e.y}"
    end
  end
end

# Trigger the event on the object:
my = MyClass.new
my.emit ClickedEvent, 10, 20 #=> "Clicked on position x=10, y=20"
```

Or another example:

```cr
require "event_handler"

# Define an event inside a namespace (MyClass::TestEvent)
class MyClass
  include EventHandler
  event TestEvent, message : String, status : Bool
end

my = MyClass.new

# Add a Proc as event handler
handler = ->(e : MyClass::TestEvent) do
  puts "Activated on #{e.class}. Message is '#{e.message}' and status is #{e.status}"
end
my.on MyClass::TestEvent, handler

# Emit the event
my.emit MyClass::TestEvent, "Hello, World!", true
#=> Activated on MyClass::TestEvent. Message is 'Hello, World!' and status is true

# Remove the handler
my.off MyClass::TestEvent, handler

# Or remove all handlers for an event at once
my.off MyClass::TestEvent
```

Every `on`/`once` also returns an `EventHandler::Subscription` — a
self-contained handle whose `#off` disconnects exactly that handler:

```crystal
subscription = my.on(MyClass::TestEvent) { |e| puts e.message }
subscription.off
```

## Documentation

### Defining events

An event can be defined via the convenient `event` macro or manually.

Using `event` creates an event class which inherits from base class `EventHandler::Event`:

```crystal
EventHandler.event ClickedEvent, x : Int32, y : Int32
```

It is a shorthand for the following line:

```crystal
class_record ClickedEvent < ::EventHandler::Event, x : Int32, y : Int32
```

(`class_record` is EventHandler's variant of Crystal's macro `record`; it creates classes instead of structs.)

If additional modification to the class is necessary, `event` accepts a block
that becomes part of the class body:

```crystal
EventHandler.event ClickedEvent, x : Int32, y : Int32 do
  def origin?
    x == 0 && y == 0
  end
end
```

Or the class can be reopened:

```crystal
EventHandler.event ClickedEvent, x : Int32, y : Int32

class ClickedEvent < EventHandler::Event
  property test : String?
end
```

Or the whole event class can be created manually; it only needs to inherit from `EventHandler::Event`
(generic event classes are not supported and are rejected at compile time; define a concrete class per instantiation):

```crystal
class ClickedEvent < EventHandler::Event
  getter x : Int32
  getter y : Int32
  property test : String?
  def initialize(@x, @y)
  end
end
```

Subclassing also works as expected:

```crystal
EventHandler.event ClickedEvent, x : Int32, y : Int32

class DoubleClickedEvent < ClickedEvent
end
```

### Adding event handlers

Event handlers can be added in a number of ways.

Using a block:

```crystal
my = MyClass.new

my.on ClickedEvent do |e|
  p "Hello"
end
```

Using a Proc:

```crystal
my = MyClass.new

# With Proc ->(){} syntax
handler = ->(e : ClickedEvent) do
  p "Hello"
  nil
end

# With Proc.new syntax
handler = Proc(ClickedEvent, Nil).new do |e|
  p "Hello"
end

my.on ClickedEvent, handler
```

Using an aliased type for Proc called `Handler`, eliminating the need to repeat type information:

```crystal
my = MyClass.new

handler = ClickedEvent::Handler.new do |e|
  p "Hello"
end

my.on ClickedEvent, handler
```

Using an existing method:

```crystal
my = MyClass.new

def on_clicked(e : ClickedEvent) : Nil
  p "Hello"
end

my.on ClickedEvent, ->on_clicked(ClickedEvent)
```

Using a variation of the last example, where if an object method is used, `self` is preserved as expected:

```crystal
class MyClass
  include EventHandler
  event ClickedEvent, x : Int32, y : Int32

  def on_clicked(e : ClickedEvent)
    p "Hello", e.x, e.y, self
    nil
  end
end
my = MyClass.new

my.on MyClass::ClickedEvent, ->my.on_clicked(MyClass::ClickedEvent)
```

Using a handler "wrapper" object explicitly (otherwise it would be created and used implicitly):

```crystal
my = MyClass.new

handler = ->(e : ClickedEvent) do
  p "Hello"
  nil
end
wrapper = EventHandler::Wrapper.new(handler: handler, once: false, async: false, at: -1)

my.on ClickedEvent, wrapper
```

Using a variation of the last example with an aliased type for Wrapper:

```crystal
my = MyClass.new

# With block
wrapper = ClickedEvent::Wrapper.new(once: false, async: false, at: -1) do |e|
  p "Hello"
end

# With Proc
handler = ->(e : ClickedEvent) do
  p "Hello"
  nil
end
wrapper = ClickedEvent::Wrapper.new(handler: handler, once: false, async: false, at: -1)

my.on ClickedEvent, wrapper
```

Using a variation of the last example, where the `Subscription` returned by
`on()` is reused to add the same handler (i.e. the same underlying wrapper
object) a second time:

```crystal
my = MyClass.new

handler = ->(e : ClickedEvent) do
  p "Hello"
  nil
end

subscription = my.on ClickedEvent, handler

my.on ClickedEvent, subscription
```

Using a Channel:

```crystal
my = MyClass.new

# With Channel(T)
channel = Channel(ClickedEvent).new

# With an aliased type
channel = ClickedEvent::Channel.new

my.on ClickedEvent, channel
```

When `on` is invoked with a channel, it implicitly creates and
adds an event handler which forwards received events into the channel.

Every event also gets a subscribe method named after it, `on_<event>`, where
`<event>` is the underscored last component of the event's class name. It takes
the same keyword options as the block form of `on` and returns the same
`Subscription`:

```crystal
my.on_clicked_event { |e| p "Hello" }
my.on_clicked_event(once: true) { |e| p "Hello" }
```

The sugar is not generated when it would be ambiguous: for an event nested
inside another event class (a generated `KeyPress::<key>` family, say), and
when two event classes in different namespaces share a last name component
(`::ClickedEvent` and `MyClass::ClickedEvent`). Subscribe to those with the
explicit `on(Type) { }` form. An emitter may also define its own method of the
same name, which then takes precedence over the generated one.

#### Subscriptions

Every form of `on` and `once` returns an `EventHandler::Subscription` — a
self-contained disconnect handle, comparable to Qt's `QMetaObject::Connection`.
Its `#off` removes exactly the handler that call registered, with no need to
restate the event type or keep the handler/wrapper around, and it is
idempotent (a second `#off`, or an `#off` after a `once:` handler already
auto-removed itself, is a no-op):

```crystal
subscription = my.on ClickedEvent do |e|
  p "Hello"
end

subscription.off # disconnected
subscription.off # no-op
```

For code that works with the identity-based forms, the subscription exposes
the underlying `Wrapper` (in the erased `Wrapper(Proc(Event, Nil))` spelling
also used by `AddHandlerEvent`/`RemoveHandlerEvent`) as `#wrapper`, and the
handler's hash as `#handler_hash` — and both `on` and `off` accept a
`Subscription` directly, as shorthand for operating on its wrapper.

A `Subscription` can also be created empty and armed later — a re-armable
single slot, where arming cancels any handler the slot already holds:

```crystal
slot = EventHandler::Subscription.new
slot.on(my, ClickedEvent) { |e| p "Hello" } # arms (cancelling any previous)
slot.active? # => true
slot.off     # cancels; safe to call twice
```

`#active?` only tells whether the subscription has been cancelled through its
own `#off`. To ask whether the handler is still installed on the emitter —
false as well once a `once:` handler has fired, or the handler was removed
through `off(type, ...)`/`remove_all_handlers` — use `#live?`:

```crystal
subscription = my.once(ClickedEvent) { |e| p "Hello" }
my.emit ClickedEvent, 1, 2
subscription.active? # => true
subscription.live?   # => false
```

Several subscriptions torn down together can be collected in an
`EventHandler::Subscriptions` bag: its `#on(target, type) { }` adds a tracked
subscription (returned, so it can still be cancelled individually), its
`#add` tracks a subscription made elsewhere or a plain teardown block (a
listener registered outside EventHandler, a timer, a file watcher), and its
`#off` cancels every remaining one (all of them even if a teardown raises; the
first exception is re-raised afterwards). Subscriptions that are no longer
live are dropped from the bag as it grows, so a long-lived bag does not
accumulate them. Both classes also answer to
`dispose`/`disposed?`, for callers whose teardown vocabulary comes from
reactive stacks.

```crystal
# `Config` stands for any non-EventHandler API that hands out a teardown handle.
subs = EventHandler::Subscriptions.new
subs.on(my, ClickedEvent) { |e| p "Hello" }
handle = Config.on_change("app.theme") { apply_theme }
subs.add { Config.off_change "app.theme", handle }
subs.off # cancels the handler and runs the teardown block, once
```

#### Event handler options

The block, Proc, and Channel forms of `on` accept the options `once`, `async`, and
`at`. The wrapper and subscription forms take none: a `Wrapper` already carries
its options (they are given to its constructor), and re-adding one registers it
with those. A wrapper can only be registered for the event its handler accepts
(the one it was built for, or a descendant of it); `on` raises `ArgumentError`
otherwise.

`once` specifies whether the handler should run only once: it is removed from the
handler list right before it runs (so it runs at most once even if the event is
re-emitted from inside a handler, and even if it raises). Default is false. In the future this option may be replaced with `times` which specifies
how many times to run before being removed.

As a convenience for adding handlers that should run only once, there is a method
named `once` available instead of the usual `on`. These two calls are equivalent:

```crystal
my.on ClickedEvent, handler, once: true, async: true, at: -1

my.once ClickedEvent, handler, async: true, at: -1
```

`async` specifies whether a handler should run synchronously or asynchronously. If
no specific value is provided, global default from `EventHandler.async` is used.
Default (`EventHandler.async?`) is false. You can either modify this default,
or specify `async` on a per-`on` basis.

An exception raised by a synchronous handler propagates to the caller of
`emit`. An asynchronous handler runs in its own Fiber, where there is no caller
to propagate to; its exception is rescued and logged at `error` level through
`EventHandler::Log` (`Log.for("event_handler")`), so it neither aborts the
process nor affects other handlers. Per Crystal's `Log` conventions nothing is
printed until the application configures a backend, e.g. with
`Log.setup_from_env`.

`at` specifies the index in the list of handlers where new handler should be inserted.
While it is possible to specify the exact position, usually this value is
`0` (`EventHandler.at_beginning`) to insert at the beginning or `-1` (`EventHandler.at_end`)
to insert at the end of list. Default is `EventHandler.at_end`. The index is
clamped to the list's bounds, so a position past either end means that end;
a wrapper replays its `at` on every registration, including into a list that
has since become shorter.

In the block forms of `on`, `once`, and `wait`, the options are keyword-only.

### Emitting events

Events can be emitted using `emit` in one of three ways:

By listing the event class and arguments one after another:

```crystal
my.emit ClickedEvent, 10, 20
```

By listing the event class and event instance one after another:

```crystal
my.emit ClickedEvent, ClickedEvent.new 10, 20
```

By creating an event instance and providing it as the single argument:

```crystal
my.emit ClickedEvent.new 10, 20
```

The handler methods will always receive one argument - the event object
with packed arguments.

The two forms that are given an event object return that object. The
first form (event class followed by the arguments) returns `nil`: when
nothing is subscribed it never builds the event object at all, and a return
type that depends on whether anyone happens to be listening is not a usable
contract. To get the event object back, construct it yourself and use one
of the other two forms.

With `emit`, a handler that raises ends the dispatch: the exception
propagates to the emitter and the handlers after it do not run. Where one
failing listener must not starve the rest (a teardown notification, say),
use `emit_rescued`. It takes the event class followed by the event object
or its arguments, runs every synchronous handler, and returns the exceptions
raised in dispatch order, or `nil` if none was:

```crystal
if errors = my.emit_rescued ClickedEvent, 10, 20
  errors.each { |ex| Log.error(exception: ex) { "handler failed" } }
end
```

### Handling events

As mentioned, handlers always receive one argument - the event object with packed arguments.

When an event is emitted using any of the available variants, such as:

```crystal
my.emit ClickedEvent, 10, 20
```

The arguments are directly accessible as getters on the event object:

```crystal
my.on ClickedEvent do |e|
  puts "Clicked on position x=#{e.x}, y=#{e.y}"
end
```

### Return values

All handlers are defined with Nil as their return type and their return
value is ignored.

```crystal
my.on ClickedEvent do |e|
  p "Hello"
end
```

If event handlers should produce a return value, the recommended way
is to subclass Event into one that contains a return value, which
the handlers will update:

```crystal
require "event_handler"

class EventWithRetval < ::EventHandler::Event
  property return_value : Int32 = 0
end

class_record ClickedEvent < EventWithRetval, x : Int32, y : Int32

class MyClass
  include ::EventHandler
end
c = MyClass.new

c.on(ClickedEvent) { |e| e.return_value += e.x + e.y }

# `emit ClickedEvent, 1, 2` would return nil (see "Emitting events"), so
# build the event first and emit the object.
event = c.emit ClickedEvent, ClickedEvent.new(1, 2)
p event.return_value #=> 3

c.emit ClickedEvent, event
p event.return_value #=> 6

c.emit event
p event.return_value #=> 9
```

Please note the above example will work correctly as long as event handlers are
invoked synchronously. Running one or more handlers asynchronously and checking
for the return value after all handlers have finished execution is currently not
addressed as part of built-in functionality.

### Inspecting event handlers

To inspect the current list of installed handlers for an event, use `handlers`:

```crystal
my.handlers ClickedEvent

my.handlers(ClickedEvent).size

my.handlers(ClickedEvent).empty?
```

Under the default compile-time settings (`EMIT_COPY_ON_WRITE = true`),
`handlers` returns a *copy* of the handler list — the published array must
never be mutated in place, so a caller modifying the result cannot corrupt an
in-flight dispatch (and cannot use it to add/remove handlers; use `on`/`off`).
With copy-on-write disabled, it exposes the live Array when one exists, and
modifying it directly modifies the handlers defined for the event — only to be
done with due caution. (An event type with no handlers installed has no list at
all; see *Storage* below. `handlers` then returns a fresh, detached empty
array.)

To check for handlers without copying anything, use `has_handlers?`:

```crystal
my.has_handlers?(ClickedEvent) # => true/false, allocation-free
```

And to check for one particular handler, by its `Wrapper`:

```crystal
my.has_handler?(ClickedEvent, subscription.wrapper.not_nil!) # => true/false
```

### Removing event handlers

Event handlers can be removed in one of six ways.

By the `Subscription` returned from `on`/`once` — the recommended way, since
it needs neither the event type nor the handler kept around:

```crystal
subscription = my.on ClickedEvent do |e|
  p "Hello"
end

subscription.off
```

(`my.off ClickedEvent, subscription` is also accepted, as shorthand for
removing by the subscription's wrapper.)

By handler Proc:

```crystal
handler = ClickedEvent::Handler.new do |e|
  p "Hello"
end

my.on ClickedEvent, handler
my.off ClickedEvent, handler
```

By handler hash:

```crystal
handler = ClickedEvent::Handler.new do |e|
  p "Hello"
end

hash = handler.hash

my.on ClickedEvent, handler
my.off ClickedEvent, hash
```

By handler wrapper object (obtained from `Subscription#wrapper`, or from an
`AddHandlerEvent`):

```crystal
handler = ClickedEvent::Handler.new {
  p "Hello"
}

subscription = my.on ClickedEvent, handler
my.off ClickedEvent, subscription.wrapper.not_nil!
```

Internally, handlers are always removed from events by removing their wrapper
object.

When wrappers are created implicitly by `on`, each invocation of `on`
gives handler a new wrapper object even if the same handler is added multiple
times for the same event. A call to
`off()` will find the first instance of this handler, then remove all
instances of its wrapper from the list (there will be only one), and then
invoke `RemoveHandlerEvent` with that instance as argument.
If a handler is added to an event more than once, it will be necessary to call
`off()` multiple times to remove all instances.

When handlers are added by using their wrappers directly, multiple identical
wrapper objects will be present in the list.
When `off()` is used to remove such handlers, all instances of their wrapper
will be removed from the list (there will be more than one) and a single
`RemoveHandlerEvent` will be emitted with that wrapper as argument.

Whether `off(Event, handler | hash)` should be removing handlers by
wrapper (like it does now) or by handler, and whether `off()` should remove
all instances (like it does now) or at most one, is still being considered.

By handler index in the `handlers` Array:

```crystal
my.off ClickedEvent, at: 0
```

By removing all handlers at once:

```crystal
# With off
my.off ClickedEvent

# With remove_all_handlers
my.remove_all_handlers ClickedEvent
```

When all handlers are removed at once, `RemoveHandlerEvent`s will be emitted as
expected, and any multiple identical wrappers will be removed according to the
above-documented behavior.
If emitting `RemoveHandlerEvent` events should be disabled when removing all handlers,
provide argument *emit* to `off` or `remove_all_handlers`, or use
`EventHandler.emit_on_remove_all?` and `EventHandler.emit_on_remove_all=`
to change the default behavior.

Every handler an emitter carries, for every event type, is removed by the
argument-less form — the usual call when the emitter itself is being torn
down:

```crystal
my.remove_all_handlers             # no RemoveHandlerEvents
my.remove_all_handlers emit: true  # announce each removal
```

Here *emit* defaults to false regardless of `EventHandler.emit_on_remove_all?`,
since a torn-down emitter rarely has a use for the notifications. With *emit*
true, the `RemoveHandlerEvent` listeners present at the call see every other
type's removals first and are removed last. Handlers this object registered on
*other* emitters are unaffected; cancel those through the `Subscription`s they
returned.

### Meta Events

There are three built-in events:

`AddHandlerEvent` - Event emitted after a handler is added for any event, including itself.

`RemoveHandlerEvent` - Event emitted after a handler is removed from any event, including itself.

`AnyEvent` - Event emitted on any event. Adding a handler for this event allows listening for all emitted events and their arguments. It is not emitted for the `AddHandlerEvent` and `RemoveHandlerEvent` that `on`/`off` raise themselves, which reach only their own handlers (one emitted explicitly with `emit` is an ordinary event and does reach `AnyEvent` handlers), nor for an `AnyEvent` emitted directly.

If an `AddHandlerEvent` handler raises, the registration that triggered it is undone (announced with a `RemoveHandlerEvent`) and the exception propagates from `on`.

As mentioned, a wrapper object is implicitly created around a handler on every `on`, to encapsulate the handler and its
subscription options (the values of `once?`, `async?`, and `at`).
`AddHandlerEvent` and `RemoveHandlerEvent` carry two fields: `event`, the event
*type* the handler was added to or removed from, and `wrapper`, the handler's
`Wrapper` object.
This allows listeners on these two meta events full insight into the added or removed handlers and their subscription data.

The `event` field can be passed straight back to the emitter: `on(type, wrapper)`, `off(type, wrapper)`, `handlers(type)` and `has_handlers?(type)` also accept an event type only known at run time. Likewise `emit(event)` accepts an event held as a plain `EventHandler::Event` (an `Array(EventHandler::Event)` element, or `AnyEvent#event`) and dispatches on its actual class:

```crystal
# Forward everything emitted on `a` to `b`
a.on(EventHandler::AnyEvent) { |any| b.emit any.event }
```

### Channels

Emitted events can also be sent through Channels. EventHandler comes with
convenience types and functions for this purpose:

Channels can be created with Channel(T) or an aliased type:

```crystal
# With Channel(T)
channel = Channel(ClickedEvent).new

# With an aliased type
channel = ClickedEvent::Channel.new
```

(Inside an event class body the alias shadows the top-level `Channel`, so an
event field that holds a channel is declared with a leading `::`, as in
`EventHandler.event Request, reply : ::Channel(String)`.)

Invoking `on` with a Channel argument will implicitly create a handler that
forwards emitted events to the Channel:

```crystal
my.on ClickedEvent, channel, async: true
```

The same behavior can also be implemented manually:

```crystal
channel = Channel(ClickedEvent).new

my.on ClickedEvent, async: true do |e|
  channel.send e
end
```

A complete example:

```crystal
require "event_handler"

EventHandler.event ClickedEvent, x : Int32, y : Int32

class My
  include EventHandler
end
my = My.new

# Create a channel, wait for event, and print it
channel = ClickedEvent::Channel.new
my.once ClickedEvent, channel, async: true
my.emit(ClickedEvent, 1,2)
p channel.receive

# Same as above, implemented manually
channel = Channel(ClickedEvent).new
my.once ClickedEvent, async: true do |e|
  channel.send e
end
my.emit(ClickedEvent, 1,2)
p channel.receive
```

### Waiting for events

Using Channels, it is also possible to wait for events.

The above example already shows blocking on `channel.receive`.
The same effect can be achieved using convenience method `wait` and
avoiding visible use of Channels:

```crystal
e = my.wait(ClickedEvent)
```

`wait` can also be invoked with code. The accepted syntax and
arguments are the same as for `once` (minus the Channel form), plus
*async_send*, which controls whether the implicit channel-forwarding handler
runs in a Fiber (default `EventHandler.async_send?`, false):

```crystal
# With a block
my.wait ClickedEvent do |e|
  p "Hello"
end

# With a Proc
handler = ClickedEvent::Handler.new do |e|
  p "Hello"
end
my.wait ClickedEvent, handler

# With a method
def on_clicked(e : ClickedEvent) : Nil
  p "Hello"
end
my.wait(ClickedEvent, ->on_clicked(ClickedEvent))
```

When waiting for events with code, two handlers are involved:

The first, visible one is the handler provided to
`wait`, containing code to execute once the event arrives.
`wait` argument *async* controls whether this handler will
run synchronously or asynchronously after the event has been
waited. This is consistent with the usual behavior and the
default value is `false` (`EventHandler.async?`).

The other, implicit one is the handler automatically created
and added to the list of event handlers. Once the event is
emitted and this handler runs, it will forward the received
event into the Channel.
`wait` argument *async_send* controls whether the event emitter
executes `channel.send` itself or in a new fiber. The channel has room for
the event, so the emitter does not block on it either way. The default value
is `false` (`EventHandler.async_send?`).

A wait ends only when the event is emitted. If its implicit handler is removed
first (`remove_all_handlers`, `off(type)`), the waiting fiber stays parked, so
tear down an emitter that may have waiters only after they have been released.

### Subclassing

Event classes can be subclassed with no restrictions:

```crystal
require "event_handler"

EventHandler.event ClickedEvent, x : Int32, y : Int32

class DoubleClickedEvent < ClickedEvent
end

class TripleClickedEvent < DoubleClickedEvent
  def initialize(@x : Int32, @y : Int32)
    @z = 0
  end

  def initialize(@x : Int32, @y : Int32, @z : Int32)
  end
end

class My
  include EventHandler

  def initialize
    on(ClickedEvent)       {|e| p e }
    on(DoubleClickedEvent) {|e| p e }
    on(TripleClickedEvent) {|e| p e }
  end
end

my = My.new
my.emit ClickedEvent, 1, 2
my.emit DoubleClickedEvent, 3, 4
my.emit TripleClickedEvent, 5, 6
my.emit TripleClickedEvent, 7, 8, 9
```

Here is an example of an Event subclass that counts the number of times
the event was instantiated:

```crystal
require "event_handler"

abstract class EventWithCount < ::EventHandler::Event
  class_property count : UInt64 = 0

  def initialize
    @@count += 1
  end
end

class ClickedEvent < EventWithCount
  getter x : Int32
  getter y : Int32
  def initialize(@x, @y)
    super()
  end
end

class My; include EventHandler end
my = My.new

# `emit type, *args` builds the event only when something is listening
# (see "Emitting events"), so a handler is needed for the count to move.
my.on(ClickedEvent) { }

4.times { my.emit ClickedEvent, 1, 2 }

p ClickedEvent.count #=> 4
```

## Storage

Handler lists are stored lazily, per emitter. Each `Event` subclass in the
program gets a compile-time index; an emitter carries a small bitmask (one bit
per event type, inline in the object) and a `Hash` from index to handler list
that is only created on its first `on`. An emitter that never subscribes to an
event type holds nothing for it, and the no-listener `emit` fast path is a
single bit test. The last `off` for a type drops its list again, so
`has_handlers?` is exact and allocation-free.

Fibers run in parallel on several threads, and an emitter may be used from all
of them: `on`/`off`/`remove_all_handlers` serialize on a per-emitter lock, and
`emit` reads without locking — the map and (under copy-on-write) the lists are
never modified once published, and each change is published atomically, so an
emit on another thread sees either the previous handlers or the new ones. A
handler added in parallel with an emit may or may not be called by it.
`Subscription` and `Subscriptions` objects are, like the standard collections,
not synchronized themselves.

This matters for programs with many emitters and many event types (a UI with
thousands of widgets and a few hundred event classes): the alternative, one
array per event type per emitter, costs a pointer per type in every object and
an allocation per type at construction. `benchmarks/emitter-footprint.cr`
measures the difference with 240 event types:

```sh
crystal run --release benchmarks/emitter-footprint.cr
```

## Compile-time tuning

Two performance optimizations are gated behind compile-time constants, both
defaulting to `true`. When a constant is `false`, no code is generated for that
path. To change one, edit its definition in `src/event_handler.cr`:

```crystal
module EventHandler
  EMIT_SKIP_WHEN_NO_HANDLERS = true
  EMIT_COPY_ON_WRITE         = true
end
```

`EMIT_SKIP_WHEN_NO_HANDLERS` (default `true`)
: `emit` returns immediately when an event has no handlers (for its type or the
catch-all `AnyEvent`), as a bit test on the emitter's subscription mask —
skipping the store lookup, the lock and any event-object allocation. When
`false`, every emit looks up (and, without copy-on-write, locks and copies) the
handler list unconditionally.

`EMIT_COPY_ON_WRITE` (default `true`)
: The handler list is immutable: `on`/`off`/`remove_all_handlers` build and swap
in a fresh array, so `emit` snapshots by reading the reference instead of copying
the array each time. When `false`, the list is mutated in place and each `emit`
copies it.

## API documentation

Run `crystal docs` as usual, then open file `docs/index.html`.

Also, see examples in the directory `examples/`.

## Testing

Run `crystal spec` as usual.

Also, see examples in the directory `examples/`.

## Thanks

* All the fine folks on Libera.Chat IRC channel #crystal-lang and on Crystal's Gitter channel https://gitter.im/crystal-lang/crystal

* Blacksmoke16 for a workable event model design

* Asterite, Absolutejam, and Tenebrousedge for additional discussion

## Other projects

List of interesting or similar projects in no particular order:

- https://github.com/Papierkorb/cute - Event-centric pub/sub model for objects inspired by the Qt framework

- https://github.com/hugoabonizio/event_emitter.cr - Idiomatic asynchronous event-driven architecture

- https://github.com/vladfaust/callbacks.cr - Expressive callbacks module for Crystal

- https://github.com/anykeyh/await_async - Provide await and async methods to Crystal

- https://github.com/firejox/CrSignals - Signals/slots notification library in Crystal

- https://github.com/crystal-community/future.cr - Provides delay, future, and lazy convenient methods

## Licensing

For licensing to use in your next project, consider
https://perens.com/2020/10/06/post-open-source-license-early-draft/ and https://licenseuse.org/.
