# Architecture

How Serega serializes objects.

## Serialization flow

Serialization has three stages. Each stage lives for a different time.

Terms:

| term | meaning | example |
|---|---|---|
| source | an object to serialize | a user |
| relation source | what a relation attribute returns for one source | `user.posts`: a source, a collection of sources, or nil |
| serialized object | the output of one source: a Hash, Struct or Data object | `{id: 1, name: "Ann"}` |
| relation value | the serialized value of a relation attribute | the serialized posts of a user |
| field selection options | the `only`, `with` and `except` options, which choose the serialized fields | `only: [:name, {posts: :title}]` |
| field selection | the fields that the field selection options and presets choose | `{only: {name: {}, posts: {title: {}}}, with: {}, except: {}}` |
| preset | a named field selection | `preset :card, only: :name` |

```
Definition   once per serializer class   Serega, SeregaAttribute, SeregaBatchLoader
     ↓
Plan         once per field selection    SeregaPlan → SeregaPlan::Point, SeregaResultBuilder per mode (made on first use)
     ↓
Run          once per serialization      SeregaEngine::Run → SeregaSourceGroup per plan (root and each relation)
```

### 1. Definition

`attribute`, `batch`, `formatter` and `plugin` calls on a serializer class make the definition:

- `SeregaAttribute` (`lib/serega/attribute.rb`): name, options and a value resolver from `lib/serega/attribute_value_resolvers/`, or an `AttributeValueResolvers::Callable` for the `:value` callable. `#value(object, context, batches:)` reads the value of one object. Each resolver inherits `AttributeValueResolvers::Base`, which gives no `#code`, no `#object_method` and a false `#const?`; the attribute asks only resolvers for them. `Callable` inherits nothing: it finds the signature of the callable once, `#call(object, ctx:, batches:)` calls the callable with the arguments its parameters take, and `#code` writes the same call as Ruby code. `#value_callable` gives the callable itself to generated code. `SeregaAttribute::ValueCode` (`lib/serega/attribute/value_code.rb`), the `#value_code` of the attribute, writes the Ruby code that reads the value: `#plain` for a resolver with code, `#callable` for a `:value` callable, `#batch` for a `:batch` attribute without `:value` (`AttributeValueResolvers::Batch#batch_code`), both with the `:default` value and the formatter.
- `SeregaAttributeNormalizer` (`lib/serega/attribute_normalizer.rb`): turns the options of one attribute into what `SeregaAttribute` keeps. The parsers of the larger options live in `lib/serega/attribute_normalizers/`: `Batch` (the loaders and the id method of `:batch`, also used by the `:batch` check), `Block` (the nested serializer of a block), `Delegate` and `HashAccess` (the value resolvers of `:delegate` and `:hash_access`) and `Preloads`.
- `SeregaConditions` (`lib/serega/conditions.rb`): the `:if`, `:unless`, `:if_value` and `:unless_value` conditions of one attribute. `SeregaAttribute#conditions` is nil for an attribute without conditions. `#satisfy?(object, context)` checks `:if` and `:unless`, `#satisfy_value?(value, context)` checks `:if_value` and `:unless_value`. `#object_conditions?` and `#value_conditions?` tell which of the two kinds the attribute has. Both methods are generated when the attribute is defined: one line of code at the file and line of the attribute, which calls the conditions directly, for example `def satisfy?(object, context) = (begin; object.active; rescue => error; ...; end)`. Thus the backtrace of a failing condition points to the attribute.
- `SeregaFormatters` (`lib/serega/formatters.rb`): `.build` makes the formatter of the `:format` option, with the `:allow_nil` option: a `SeregaFormatters::Callable` (`lib/serega/formatters/callable.rb`) for a callable, a `SeregaFormatters::Method` (`lib/serega/formatters/method.rb`) for a method name, or a method name with arguments. `formatter` builds one per named formatter, and the attributes that name it share it. `Method#code` calls the method directly, for example `(source.created_at)&.iso8601(3)`: literal arguments are written in the code (`SeregaUtils::RubyLiteral`), other arguments are read from `FORMATTER_ARGS`, and a method name that is not plain is called with `public_send`. `Callable#code` adds the callable call to the value code of the attribute. A formatter that takes the context has no code, and `SeregaAttribute#value` formats the value with `#call(value, context)`.
- `SeregaBatchLoader` (`lib/serega/batch_loader.rb`): a named block that loads values of many sources in one call. `batch` adds a named loader to the serializer. A loader given directly as the `:batch` option of an attribute belongs to that attribute (`SeregaAttribute#inline_batch_loader`) and is named after it.

The first plan locks the class. Later definition calls raise. Locking a serializer with a presenter defines the presenter delegators of the attributes that read a method of the object (`SeregaAttribute#object_method`), in the Ractor that defines the serializer. Other delegators are defined on the first `method_missing` call. Other Ractors can not define methods in a class of the main Ractor, thus `make_shareable!` freezes the presenter `Delegators` module, and `Serega.local_presenter` gives each Ractor its own subclass of the presenter (`SeregaUtils::RactorLocal`), which defines delegators in its own `Delegators` module. Each Ractor builds its own plans, thus `SeregaPlan#presenter` keeps the `local_presenter` of the Ractor that built the plan, and `SeregaSourceGroup` wraps sources in it.

Locking also calls `SeregaAttribute#check_presenter` on each attribute. It sets `#reads_presenter?` when the attribute reads its object through the presenter: the presenter answers one of its `#source_methods` itself (`SeregaPresenter.presents_any?`: it defines the method, not as a delegator, or it defines its own `method_missing`), or `#source_methods` is nil because the object reaches a `:value` callable, a batch loader or a callable `:if` or `:unless` condition. `#source_methods` joins the methods that the value resolver (`AttributeValueResolvers::Base#source_methods`) and the Symbol conditions (`SeregaConditions#source_methods`) call on the object. The flag is set at lock, because a `presenter` block can come after the attribute. A plan keeps the presenter only when one of its points reads through it, thus `only: [:id]` wraps no source.

`Serega.make_shareable!` locks the class and its nested serializers defined with blocks. Where Ruby has Ractors, it makes the definitions shareable with `Ractor.make_shareable` (`SeregaShareable`, `lib/serega/shareable.rb`, loaded by `make_shareable!`): the attributes, batch loaders, formatters, config and other class instance variables, and the `SeregaAttributeValues` constants. A definition that can not be shared stays as it is, and the serializer serializes in the main Ractor only; other Ractors get the first reason as a `SeregaError`. Config objects build their lazy parts in `#freeze`. `SeregaPlan` raises in other Ractors when its serializer is not shareable.

### 2. Plan

`UserSerializer.new(only:, except:, with:)` gets a `SeregaPlan` from `SeregaPlan::Cache`.

- `SeregaPlan` (`lib/serega/plan.rb`): the attributes to serialize, as `SeregaPlan::Point`s, in definition order. It takes its serializer from its selection, and makes one point per attribute of the selection. A plan keeps its selection. A child plan raises `DepthLimitError` when it nests deeper than `config.depth_limit` of the root serializer, or, without a limit, when a parent plan has an equal selection (`Selection#==`): the plan would repeat without end, and an infinite plan must repeat a selection.
- `SeregaPlan::Selection` (`lib/serega/plan/selection.rb`): the attributes a plan serializes, selected with the parsed `only`, `with` and `except` options and the `:hide` option of each attribute. `#attributes` returns the selected attributes. `#child(attribute)` returns the selection of the relation serializer with the selection of the relation, merged into the presets and the `only`, `with` and `except` options of the relation, or nil. The attribute keeps these options as one preset definition (`SeregaAttribute#selection`); `SeregaValidations::CheckRelationSelection` checks the attributes they name when the plan is built, for a relation serializer that was a String, a Proc or a block at definition for an attribute without a relation. `#preloads(attribute)` returns the preloads of the point, the preloads of the attribute. `#builder_class` returns the result builder class of the plan, `SeregaResultBuilder`. Each plan takes the builder class of its own selection. The plan reads the attributes once, after it locks the serializer. The selection makes no object per attribute: plan building is on the path of `Serega.new` with a field selection that misses the plan cache.
- `SeregaPlan::Point` (`lib/serega/plan/point.rb`): one attribute in a plan, with the preloads its selection gives. A point made with a child selection has a `child_plan`: `SeregaPlan.new(child_selection, point)`. A plan takes its serializer from its selection.
- `SeregaResultBuilder` (`lib/serega/result_builder.rb`): builds the serialized objects of a plan in one mode with its generated `#call` method. A plan keeps one builder per mode, made with the builder class of its selection. Only a plan with `SeregaResultBuilder` has a `direct_hash_builder`. `SeregaResultBuilder.new` defines the generated methods on the singleton class of the builder. `SeregaPlan::Cache` (`lib/serega/plan/cache.rb`) keeps up to `max_cached_plans_per_serializer_count` plans with parameters (20 by default), and their builders with them. A planner gives the parameters their meaning: `SeregaPlan::SelectionPlanner` (`lib/serega/plan/selection_planner.rb`) parses the `only`, `with` and `except` field selection options, merges them with the selection of the requested presets, checks them, and builds the plan of a `Selection`. `SeregaPlan::Presets` (`lib/serega/plan/presets.rb`) defines, checks and merges presets. A preset keeps the names of the presets it includes and its own parsed selection. The included presets are merged when a plan is built, thus a redefined preset changes the presets that include it. A definition checks everything known at that time (`SeregaValidations::CheckPresetParams`), except the nested fields of a relation with a String or Proc serializer, which may be defined later. Neither `lock` nor a call checks presets again: the merged selection of a call is checked like any other, when its plan is built. Only a plan locks its serializer. The cache keeps the plan without parameters, which the planner builds from no parameters, and never removes it. The cache takes up to four parameters as separate arguments: an Array, a splat or a Struct would allocate on every `Serega.new`. It keeps a plan by the hash of the hash values of the parameters, and compares each given parameter with the cached one: an Array of the parameters as the key hashes and compares nested arrays inside a recursion guard, which costs more than serializing one object. A lone parameter is keyed by its own hash, salted by its position, without the Array. Parameters with the same hash as cached ones replace them. A shareable serializer has a `SeregaPlan::PerRactorCache` (`lib/serega/plan/per_ractor_cache.rb`, loaded by `make_shareable!`): each Ractor keeps its own `SeregaPlan::Cache` in `SeregaUtils::RactorLocal`, a Ractor-local storage by key, under a key of the serializer and the planner. The serializer class keeps the `Data` and `Struct` classes of the serialized objects by member names (`data_class_for`, `struct_class_for`), and other Ractors keep new ones in `SeregaUtils::RactorLocal`.
- `SeregaResultCode` (`lib/serega/result_code.rb`): generates the code of `SeregaResultBuilder#call` from the plan points. The method reads all values of a source, then makes its serialized object in one step: a Hash literal, `Struct.new` or `Data.new`. The method reads plain attributes with their `SeregaAttribute::ValueCode#plain`, for example `source.full_name`, and reads the `:const`, `:default` and formatter values from the `SeregaAttributeValues` constants (see below). `SeregaResultBuilder.new` sets `SeregaAttributeValues` as a constant of the singleton class of the builder: a string `class_eval` keeps the lexical scope of its caller, where `SeregaAttributeValues` is `Serega::SeregaAttributeValues`. An attribute with a `:value` callable calls it with its `SeregaAttribute::ValueCode#callable`, for example `callable_2.call(source, context)`, from a local variable that the method sets once from `SeregaAttribute#value_callable`; the `:default` value and the formatter come from the same constants. A `:batch` attribute without `:value` reads its value with `SeregaAttribute::ValueCode#batch`, for example `batch_3[source.id]`, or `batch_3[source.__getobj__.id]` for a loader with `presenter: false` in a plan with a presenter, from the loaded batch of its loader, which the method reads once into a local variable: `batch_3 = batches[3].fetch(:ratings)`. `SeregaSourceGroup#batches_for` loads every loader of a point, also for an empty group, thus the key is always there. Other attributes call `SeregaAttribute#value`: attributes with a formatter that takes the context. A conditional attribute (`:if`, `:unless`, `:if_value`, `:unless_value`) gets `SeregaEngine::SKIP` when it fails a condition: a serialized Hash gets no key for it, a Struct or Data gets nil. Only conditional points get the code that checks conditions. The Hash key of a point is `SeregaAttribute#key`, the attribute name changed by `config.key_transform` when the attribute is defined, a Symbol or a String; the attribute name is the key as a Symbol. With `config.compact` of the serializer, `SeregaResultBuilder.new` passes `compact: true`: the serialized Hash starts empty and gets no key for a `nil` value either. Plans with relations get a `#collect(sources, context, batches)` method too: one loop per relation point (`RelationPointCode#collect`) reads the relation sources with the code of an `AttributePointCode`, with its `:if` and `:unless` conditions only, then appends the child sources and writes the pulls inline, with an `instance_of?(Array)` check before `SeregaUtils::CollectionDetector`; it returns the child sources and the pulls of each relation point, one after another. The `:if_value` and `:unless_value` conditions of a relation check its serialized relation value in `#call`, after the child group is built. Points without relations and batch loaders get a `#call_one(source, context)` method too: it returns the serialized object of one source, without the Array and the loop of `#call`. Each method sets only the local variables its code reads. Each point gets a code object from `lib/serega/result_code/`: `RelationPointCode` for a point with a child plan, `AttributePointCode` for other points, both under `PointCode`. It writes the local variables, the value code, the Hash pair and the Struct or Data argument of its point.
- `SeregaAttributeValues` (`lib/serega/attribute_values.rb`): the values of the attributes that generated code reads, by attribute name. `CONSTANTS` and `DEFAULTS` hold the `:const` and `:default` values, `FORMATTERS` the formatter callables and `FORMATTER_ARGS` the arguments of method formatters, for example `(value = source.email).nil? ? SeregaAttributeValues::DEFAULTS[:email] : value` and `SeregaAttributeValues::FORMATTERS[:balance].call(source.balance)`. `SeregaAttribute` stores the values of each attribute when the attribute is defined. Each serializer has its own subclass, thus a child serializer keeps the values of its parent apart.

### 3. Run

`SeregaEngine::Run` (`lib/serega/engine/run.rb`) is one serialization. It has the mode, the context, and the source groups: one root group and one group per relation. A group holds the sources of one plan. It serializes the groups in two passes.

The flow of `UserSerializer.to_h(users, only: [:id, :posts], context: {})` (`lib/serega.rb`). `to_data` and `to_struct` do the same with the `:data` and `:struct` modes, and `to_json` encodes the `to_h` result with `JSON.generate`:

```
UserSerializer.to_h(object, only:, with:, except:, preset:, context:, many:)
├─ serializer = UserSerializer.new(only:, with:, except:, preset:)
│  └─ plan = plan_cache.fetch(only, with, except, preset) stage 2, cached plan or a new one
│
└─ serializer.to_h(object, context:, many:)              serialize_to(:hash, object, context, many, FROZEN_EMPTY_HASH)
   ├─ CheckSerializeKeywords.call(context, many)
   ├─ context, or the frozen empty Hash
   ├─ prepare_objects                                     calls the prepare_initial_objects handler, when there is one
   ├─ many, or detected from the object                  CollectionDetector.call(object, plan.collection_classes)
   └─ serialize(object, opts, context, many, mode)        patched by :root, :metadata, :context_metadata
      └─ SeregaEngine::Run.call(plan, object, many, mode, context)
         ├─ flat plan only, and nothing below:
         │  ├─ result_builder = plan.result_builder(mode)
         │  ├─ many: false: result_builder.call_one(object, context)        one serialized object, and nothing below
         │  ├─ pull = Pulls.append(sources, object, many)
         │  └─ result_builder.call_one(object, context) for SINGLE_SOURCE, or result_builder.call(sources, context, nil, nil)
         │
         ├─ root_group = root_source_group(plan, object, many)
         │  ├─ sources = []
         │  ├─ pull = Pulls.append(sources, object, many)
         │  │    appends the root source(s) to `sources`, and returns the pull (see below)
         │  └─ new_source_group(plan, sources, [pull])
         │
         ├─ source_groups = discover(root_group)                 all groups, a child group after its parent
         │  └─ for each group, also the child groups returned on the way
         │     └─ child_groups = source_group.discover
         │        ├─ run_preloads                                   once per group
         │        ├─ batches = relation_batches                     batches_for(point) of the relation points
         │        ├─ collected = result_builder.collect(sources, context, batches)
         │        │  └─ for each relation point: reads user.posts of each user, appends the
         │        │     child sources and writes the pull of each user
         │        └─ for each relation point
         │           └─ child_group = run.new_source_group(point.child_plan, child_sources, pulls)
         │
         ├─ build(source_groups)                                 from the last group up
         │  └─ source_group.build
         │     ├─ batches = batches_for(point)                     once per group
         │     ├─ relations = SeregaEngine::Pulls.take!(child_group.serialized, child_group.pulls)   per relation point
         │     ├─ result_builder = plan.result_builder(mode)       kept by the plan, one per mode
         │     │  └─ first build of the plan in this mode only:
         │     │     └─ SeregaResultBuilder.new(serializer_class, mode, points)
         │     │        ├─ builder_class = Class.new(SeregaResultBuilder)
         │     │        ├─ call_code = SeregaResultCode.new(mode, points).to_s   not kept
         │     │        ├─ builder_class.class_eval(call_code)      defines #call on the builder class
         │     │        └─ builder_class.new(serializer_class, mode, points)
         │     └─ serialized = result_builder.call(sources, context, batches, relations)
         │
         └─ root_group.root_value      one serialized object for SINGLE_SOURCE, or all of them
```

A flat plan (`SeregaPlan#flat?`) has no relations, preloads, batch loaders and presenter. Its sources need no source groups, thus `Run.call` builds them with the result builder of the plan, without a run. One source is built with `#call_one`, without the sources Array. It returns the serialized root like `Run#call`. A flat root plan of a serializer without `prepare_initial_objects` keeps its hash builder (`SeregaPlan#direct_hash_builder`), and `Serega#call` calls its `#call_one` directly for one object (`many: false`, or no `many` and an object that is not a collection), without `#serialize` and `Run.call`. The `:root` plugin, which the plugins that wrap `#serialize` need, replaces `#call`.

`SeregaSourceGroup` (`lib/serega/source_group.rb`) holds all sources of one plan in one run.

- `#initialize` wraps the sources in the presenter of the plan, when it has one. Preload handlers and batch loaders with `presenter: false` get the original sources. The group keeps the pulls of its parent group.
- `#discover` runs the preloads, reads the relation sources with the generated `#collect` of the result builder, and returns one child group per relation.
- `#build` builds the serialized objects. The child groups are built before it. It takes the relation values from the serialized objects of each child group with the pulls of the child group.

### Pulls

`SeregaEngine::Pulls` (`lib/serega/engine/pulls.rb`) handles the pulls. The generated `SeregaResultBuilder#collect` reads the relation source of each source of the parent group, appends the sources of all relation sources, in order, to the child sources of the relation point, and writes the pull of each relation source. `.append(sources, relation_source, many, known_classes)` does the same for the root objects of a run. A pull says what `.take!` takes for it from the serialized objects:

| relation source | pull | relation value |
|---|---|---|
| one source | `SeregaEngine::Pulls::SINGLE_SOURCE` | the next serialized object |
| collection of N sources | `N` | Array of the next N serialized objects |
| `nil` | `nil` | `nil` |
| skipped by its `:if` or `:unless` condition | `SeregaEngine::SKIP` | no key, or nil |

`SeregaUtils::CollectionDetector` checks whether a relation source or a root object is a collection: an Array, or an `Enumerable` that is not a `Hash` or `Struct`. `is_a?(Enumerable)` checks all ancestors of a class that does not include `Enumerable`, about 120 ns for an ActiveRecord model. Thus the detector remembers the answer by class in a Hash compared by identity, up to 8 classes: `SeregaPlan#collection_classes` for the root objects, and `SeregaPlan::Point#collection_classes` for the relation sources of a relation point. Plans belong to one Ractor, through the plan cache, thus these Hashes need no Ractor-local storage. Its callers (the generated `#collect`, `Pulls.append` and the `many` detection of `Serega#call` and `#serialize_to`) check `instance_of?(Array)` before they call it, thus an Array needs no lookup.

A conditional relation uses `.collect_conditional`, which keeps `SKIP` as the pull. `Run#call` and the flat build use `.append` for the root. The serialized objects of a group follow the order of its sources, thus `.take!(serialized, pulls)` takes them from the front, one pull after another, and empties them: the parent group takes them once, during its build. The root group has one pull: `Run#call` returns its one serialized object for `SINGLE_SOURCE`, or all its serialized objects.

The keys of a serialized object follow the order of the plan points. The values are read source by source. Relation values and preloads of a group are read in the discover pass, before the other values.

### Example

`UserSerializer.to_h([ann, bob, cat])`, where a user has posts and an avatar, and a post has comments:

| user | posts | avatar |
|---|---|---|
| ann | `[p1, p2]` (p1 has comments c1, c2; p2 has none) | `a1` |
| bob | `nil` | `nil` |
| cat | `[p3]` (p3 has comment c3) | `a3` |

Discover pass, from the root group down. Each group makes one child group per relation:

```
users group: [ann, bob, cat]                    pulls: [3]                   one collection of 3 users
│
├─ posts relation → posts group
│    sources: [p1, p2, p3]                      posts of all users, in user order
│    pulls:   [2, nil, 1]                       one per user: ann 2 posts, bob nil, cat 1 post
│    │
│    └─ comments relation → comments group
│         sources: [c1, c2, c3]                 comments of all posts, in post order
│         pulls:   [2, 0, 1]                    one per post: p1 2 comments, p2 none, p3 1 comment
│
└─ avatar relation → avatars group
     sources: [a1, a3]
     pulls:   [SINGLE_SOURCE, nil, SINGLE_SOURCE]
```

`Run#discover` returns the groups in discover order: `[users, posts, avatars, comments]`. A batch loader or preload of the posts group runs once, for all 3 posts.

Build pass, from the last group up. `S(x)` is the serialized object of `x`:

```
comments group   serialized:      [S(c1), S(c2), S(c3)]
                 relation_values: [[S(c1), S(c2)], [], [S(c3)]]          comments of p1, p2, p3

avatars group    serialized:      [S(a1), S(a3)]
                 relation_values: [S(a1), nil, S(a3)]                    avatar of ann, bob, cat

posts group      serialized:      [S(p1), S(p2), S(p3)]                  with the comments values
                 relation_values: [[S(p1), S(p2)], nil, [S(p3)]]         posts of ann, bob, cat

users group      serialized:      [S(ann), S(bob), S(cat)]               with the posts and avatar values
                 pulls: [3], thus Run.call returns [S(ann), S(bob), S(cat)]
```

### When the `#call` method is generated

The build pass generates the `#call` method of a plan the first time it builds a group of this plan in a serialization mode:

1. `plan.result_builder(mode)` finds no builder of this mode in the plan.
2. `SeregaResultBuilder.new(serializer_class, mode, points)` gets the code from `SeregaResultCode.new(mode, points).to_s`, and defines `#call` (and `#call_one`) on the singleton class of the builder with `class_eval`. This takes about 150 µs for 10 attributes (Ruby 4.0 with YJIT).
3. Nothing keeps the `SeregaResultCode` object or the code string. The plan keeps the builder, and the builder its class with the generated `#call`. Later builds of the plan in this mode call the same method.

A child plan belongs to its parent plan, thus it keeps its builders as long as the parent plan lives. How long a plan lives:

| plan | lives | `#call` is generated |
|---|---|---|
| without a field selection | as long as the serializer class | once per mode |
| with a field selection, cached (`max_cached_plans_per_serializer_count`, 20 by default) | until the cache removes it | once per mode while cached |
| with a field selection, cache disabled (`0`) | one serialization | in each serialization |

### Build order

The build pass builds the groups in reverse order: the serialized related objects must be ready before the serialized objects that hold them.

- `Run#discover` puts a child group after the group that reads its relation sources. Thus a child group always comes after its parent group: `[users, posts, avatars, comments]`.
- A serialized object holds the serialized related objects: a serialized user holds serialized posts, a serialized post holds serialized comments.
- `reverse_each` builds `comments`, then `avatars`, then `posts`, then `users`. When a group builds, the groups of its relations are already built.

A group depends only on groups added after it. A recursive serializer, for example user → friends → users, adds new groups further down the list. Thus the reverse order is always valid.

A build from the root down must assign the relation values after it makes the serialized parent objects. A `Data` object is frozen when it is made, thus it can not get values later.

### Errors

`SeregaUtils::SerializedAttributeError` adds the attribute name, the serializer class and the line where the attribute is defined to an error raised while a value is read, preloaded or batch loaded:

```
undefined method 'bar' for an instance of User
(when serializing the 'foo' attribute in UserSerializer, app/serializers/user_serializer.rb:3)
```

An error raised by an `:if`, `:unless`, `:if_value` or `:unless_value` condition names the condition:

```
undefined method 'active?' for an instance of User
(when checking the :if condition of the 'email' attribute in UserSerializer, app/serializers/user_serializer.rb:4)
```

Each value read in the generated `#call` has its own `rescue`. Conditions are checked outside it, thus an error gets one of these lines.

`Serega.attribute` records the location: the first caller outside Serega's own files. A subclass keeps the location of the parent attribute.

The generated `#call` has a virtual file name. For an error raised there, `SerializedAttributeError` puts a line at the attribute above the line of the generated code, thus the backtrace points to the attribute too:

```
app/models/user.rb:12:in 'User#full_name'
app/serializers/user_serializer.rb:3:in 'attribute :full_name of UserSerializer'
(serega generated code):20:in 'call'
lib/serega/source_group.rb:78:in 'Serega::SeregaSourceGroup#build'
```

It finds the line of the generated code as the first line from the bottom that differs from the call stack of the rescue: there the backtrace has the line of the read, the call stack the line of the rescue. Ruby 3.3 has an extra `rescue in` line in the call stack, and the match does not depend on it. `backtrace_locations` keeps the lines without the attribute line.

## Per-serializer classes

Each serializer class gets subclasses of `SeregaConfig` and `SeregaAttributeValues` in its `inherited` hook (`lib/serega.rb`), for example `UserSerializer::SeregaConfig`. Plugins include their config modules into the `SeregaConfig` subclass, thus a plugin changes only the config of the serializer that loads it, and of the serializer's subclasses. `SeregaAttributeValues` holds the value methods of the serializer's attributes. Other internal classes are shared by all serializers, and plugins do not include modules into them: an attribute, its normalizer and its params check, a plan and a plans cache get their serializer in `new`, a plan point and a source group read it from their plan, and each result builder defines its generated methods on its singleton class.

## Where plugins change the flow

| plugin | patched method | change |
|---|---|---|
| `:root` | `Serega#serialize` | wraps the serialized object(s): `{root => serialized}` |
| `:metadata`, `:context_metadata` | `Serega#serialize` | add metadata keys next to the root key |
| `:activerecord_preloads` | `preload_with` handler | runs `ActiveRecord::Associations::Preloader` in `SeregaSourceGroup#run_preloads` |

A patched method has a "Patched in:" line in its doc comment.

## Checks

Run `bundle exec rake` before a commit. It runs the specs and rubocop. The specs must keep 100% line and branch coverage.
