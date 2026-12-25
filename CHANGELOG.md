# CHANGELOG

## [Unreleased]

- **Breaking:** with a presenter, batch loaders receive the original objects,
  and the `:id` option of `:batch` is a method of the original object. Remove
  `__getobj__` calls from loaders. See
  [Batch Loading](docs/batch-loading.md#records-without-an-id).
- `configure do |config| ... end` groups config settings in a block. See
  [Configuration](docs/configuration.md).

## [0.52.1] - 2026-11-16

- Documentation changes:
  [#399](https://github.com/andreyruby/serega/pull/399),
  [#400](https://github.com/andreyruby/serega/pull/400),
  [#402](https://github.com/andreyruby/serega/pull/402),
  [#403](https://github.com/andreyruby/serega/pull/403).

## [0.52.0] - 2026-11-16

- **Breaking:** the `check_selection:` option and `config.check_selection` are
  removed: an unknown field always raises `Serega::AttributeNotExist`. See
  [Unknown fields](docs/selecting-fields.md#unknown-fields).
- `config.many` sets how a serializer serializes an object without a `:many`
  option, as the root and as a relation; with `config.many = true`, a nil
  relation is `[]`. See [Serializing](docs/serializing.md).
- The batch loader signature error lists `(objects, ctx)`, which loaders
  accept too. See [Batch Loading](docs/batch-loading.md).
- Errors put their advice on a `(hint: ...)` line, as the depth limit errors
  do: serializing in other Ractors, `:preload` without a preload handler, an
  attribute block without a base serializer or without attributes, and
  `:hash_access` with `:delegate`. See [Errors](docs/errors.md).
- A response serializer with `data` and `meta` attributes replaces the
  deprecated `:root` and `:metadata` plugins. See
  [Response Serializers](docs/responses.md).
- Loading the `:root`, `:metadata` or `:context_metadata` plugin prints a
  deprecation warning; `config.deprecation_warnings = false` hides it. See
  [Root Key and Metadata](docs/root-and-metadata.md).
- The gem includes the guides in `docs/`, so they can be read in the
  installed gem, next to README.md. See [Guides](docs/README.md).
- New guides: [Relations](docs/relations.md), [Presets](docs/presets.md),
  [camelCase Keys](docs/camel-case.md) and
  [Testing Serializers](docs/testing.md).

## [0.51.1] - 2026-11-16

- Relations that nest in a cycle, shown by default without `config.depth_limit`,
  raise `Serega::DepthLimitError` instead of overflowing the stack. See
  [Depth limit](docs/relations.md#limiting-nesting-depth).
- `preload_with nil` and `prepare_initial_objects nil` raise
  `Serega::SeregaError`, as with other values that are not callable. Before,
  they returned the registered handler. With `nil` and a block, they raise
  that they accept a callable or a block, not both.

## [0.51.0] - 2026-11-15

- **Breaking:** `check_initiate_params` is renamed to `check_selection`, in
  calls and in config: `config.check_selection = false`. See
  [Selecting fields](docs/selecting-fields.md).
- `preset` saves `:only`, `:with` and `:except` under a name, and the
  `preset:` option selects its fields: `to_h(user, preset: :card)`. A preset
  can include other presets, and merges with the options of the call. An
  undefined preset raises `Serega::PresetNotExist`. See
  [Presets](docs/presets.md).
- `:only`, `:with` and `:except` on a relation select its fields by default:
  `attribute :posts, serializer: PostSerializer, only: [:id, :title]`. See
  [Field selection options of a relation](docs/presets.md#field-selection-options-of-a-relation).
- `preset:` on a relation serializes the fields of a preset of its
  serializer: `attribute :posts, serializer: PostSerializer, preset: :summary`.
  See [Preset on a relation](docs/presets.md#preset-on-a-relation).
- `Serega::DepthLimitError#details` adds a line that names the serializer
  whose `config.depth_limit` to increase. See
  [Depth limit](docs/relations.md#limiting-nesting-depth).
- `config.key_transform` changes attribute keys: `:camel_case` gives
  `firstName` for `first_name`, and a callable gives any key, a String too.
  Fields are selected by the new names. See
  [Key transformation](docs/camel-case.md).
- `config.compact = true` leaves out keys with `nil` values from serialized
  Hashes. See [Leaving out nil values](docs/conditional-attributes.md#leaving-out-nil-values).
- Relations accept `:if_value` and `:unless_value`. They check the serialized
  relation value, for example `unless_value: :empty?` leaves out an empty
  list. See [Conditional attributes](docs/conditional-attributes.md#conditions-on-relations).
- Fields selected without presenter methods skip the presenter wrapper and
  serialize up to 3 times faster. On a microbenchmark with `only:` and four
  plain fields, one object went from 698 ns to 249 ns, and 100 objects from
  15.4 µs to 5.4 µs. See [Presenter](docs/presenter.md).
- Attributes with a `:value` callable serialize up to 20% faster: the
  generated code calls the callable directly. On a microbenchmark with five
  callables and two plain fields, 100 objects went from 27.7 µs to 21.8 µs,
  and one object from 386 ns to 317 ns.
- `:batch` attributes without a `:value` callable serialize up to 44% faster:
  the generated code reads the loaded batch directly. On a microbenchmark
  with three batch attributes and two plain fields, 100 objects went from
  29.8 µs to 16.8 µs, and one object from 1.21 µs to 1.07 µs.
- Relations serialize up to 11% faster: generated code reads the related
  objects and collects them in one loop per relation. On a microbenchmark
  with 100 users, 500 posts and 1500 comments, serialization went from
  144.9 µs to 128.3 µs, and one user from 3.48 µs to 3.30 µs.
- Attributes are defined 2.5 times faster, thus serializers load faster:
  an attribute no longer generates a read method. A serializer with 20
  attributes is defined in 71 µs instead of 181 µs.

## [0.50.0] - 2026-10-31

- **BREAKING**: `plugin :activerecord_preloads` requires ActiveRecord 8.0 or later.
  See [ActiveRecord](docs/preloads.md#activerecord).
- **BREAKING**: `:if_value` and `:unless_value` raise on an attribute with a block,
  as with `:serializer`. See [Conditional attributes](docs/conditional-attributes.md).
- **BREAKING**: `plugin` takes only the names of the built-in plugins: `:root`,
  `:metadata`, `:context_metadata` and `:activerecord_preloads`. Custom plugin
  modules are not supported. See [Root key and metadata](docs/root-and-metadata.md).
- **BREAKING**: Moved the `:explicit_many_option` plugin to core: set
  `config.require_many = true` in place of `plugin :explicit_many_option`.
  See [`:many`](docs/relations.md#many).
- **BREAKING**: Moved the `:string_modifiers` plugin to core: `:only`,
  `:except` and `:with` accept one String like `"name,posts(title)"`. Remove
  `plugin :string_modifiers`. See [Fields from a request](docs/selecting-fields.md#fields-from-a-request).
- **BREAKING**: Removed the `:camel_case` plugin. Name camelCase attributes
  directly: `attribute :firstName, method: :first_name`. See
  [Attribute names](docs/attributes.md#attribute-names).
- The guides and the API docs are published at
  [andreyruby.github.io/serega](https://andreyruby.github.io/serega/).
- The gem ships RBS type signatures of its public API in
  [`sig/`](sig/serega.rbs).
- `.attributes` returns the attributes by name. See
  [Listing attributes](docs/attributes.md#listing-attributes).
- **BREAKING**: `:only` with only nested fields of a level hides no fields of
  that level when `:except` or `:with` names fields there: each relation can
  use its own option. See [Combining options](docs/selecting-fields.md#combining-options).
- Add `.to_json` / `#to_json`, `JSON.generate` of the `.to_h` result. See
  [JSON](docs/serializing.md#json).
- **BREAKING**: Moved the depth limit from the `:depth_limit` plugin to core:
  set `config.depth_limit = 10` in place of `plugin :depth_limit, limit: 10`.
  See [Depth limit](docs/relations.md#limiting-nesting-depth).
- Serializers that end with `make_shareable!` serialize in other Ractors.
  See [Ractors](docs/ractors.md).
- **BREAKING**: Raise the minimum supported Ruby version to 3.3. Ruby 3.2 has
  reached its end of life.
- **BREAKING**: `new`, `to_h`, `to_data`, `to_struct` and `call` take keyword
  arguments: pass a Hash of options with `**`, with Symbol keys. Unknown options
  raise `ArgumentError`. See [Serializing](docs/serializing.md).
- **BREAKING**: Plugin `:root`: `.to_data` returns a Hash with `Data` objects
  under the root key. See [Root key](docs/root-and-metadata.md#root-key).
- **BREAKING**: Moved the `:if`, `:unless`, `:if_value` and `:unless_value`
  attribute options from the `:if` plugin to core. Remove `plugin :if` from
  your serializers — loading it raises `Plugin :if does not exist`.
  See [Conditional Attributes](docs/conditional-attributes.md).
- **BREAKING**: Conditional attributes: `.to_data` returns `nil` for skipped
  attributes. See [Conditional Attributes](docs/conditional-attributes.md).
- **BREAKING**: Moved the `:format` attribute option from the `:formatters`
  plugin to core. Remove `plugin :formatters` from your serializers — loading
  it raises `Plugin 'formatters' does not exist`. Define named formatters with
  `formatter :money, ->(cents) { cents / 100.0 }` or with a block.
  See [Formatting Values](docs/formatters.md).
- Formatters can be a method name (`formatter :string, :to_s`), an Array of a
  method name and its arguments (`formatter :iso8601, [:iso8601, 3]`), or a
  callable that receives the value and the context (`->(cents, ctx) { ... }`
  or `->(cents, ctx:) { ... }`). The `allow_nil: true` option keeps `nil`
  values: `formatter :iso8601, [:iso8601, 3], allow_nil: true`, or inline
  `format: {use: [:round, 2], allow_nil: true}`.
  See [Formatting Values](docs/formatters.md).
- Add `.to_struct` / `#to_struct` to serialize objects to Ruby `Struct`
  objects. See [Serializing](docs/serializing.md).
- `.to_struct` and `.to_data` raise `Serega::SeregaError` for attribute names
  that can not be `Struct` or `Data` members.
  See [Serializing](docs/serializing.md).
- **BREAKING**: Serializers are locked once they serialize something. Changing
  a locked serializer raises an error.
  See [Locked serializers](docs/attributes.md#configure-before-the-first-serialization).
- **BREAKING**: The context is a frozen empty Hash when the `:context` option
  is not given. See [Using Context](docs/context.md).
- Faster serialization.
- Serialization errors show where the failing attribute is defined.
  See [Nested serializers](docs/relations.md#nested-serializers-defined-with-a-block).
- Backtraces of errors in attributes have a line at the attribute.
  See [Errors in attributes](docs/errors.md#errors-in-attributes).
- Errors raised by conditional attribute options name the condition.
  See [Conditional Attributes](docs/conditional-attributes.md).
- Conditional attributes check `:unless` only when `:if` passes.
  See [Conditional Attributes](docs/conditional-attributes.md).
- `config.max_cached_plans_per_serializer_count` is 20 by default.
  See [Configuration](docs/configuration.md).
- Cache the serialization plan built without `:only`/`:except`/`:with`
  modifiers.
- **BREAKING**: `batch: true` and `batch: {id: ...}` raise when no batch loader
  named after the attribute is defined before it, like `batch: :loader_name`.
  See [Batch Loading](docs/batch-loading.md).
- Fix defining a child serializer of a serializer with an attribute that uses a
  named batch loader.
- Fix a batch loader given directly to the `:batch` option replacing the named
  batch loader with the same name. The loader belongs to its attribute.
  See [Batch Loading](docs/batch-loading.md).
- Fix a batch loader given directly to the `:batch` option together with the
  `:value` option.
- Fix keyword arguments of methods called on presenters.
- Fix presenter methods that call `super` being replaced by delegators after
  the first serialization.
- Fix `NoMethodError` raised by the plan cache when serializing with the
  `:check_initiate_params` option.
- Fix `Serega.new` changing the given modifiers Hash with String keys.
- Fix plugins `:metadata` and `:context_metadata` changing Hashes returned by
  meta attributes when merging other metadata into them.
- Fix the plan cache returning a plan of other modifiers that list the same
  attribute names in different nesting.
- Fix `Method` objects with a context parameter, for example
  `if: EmailPolicy.method(:visible?)`, being called without the context.
- **BREAKING**: Fix `config.context_metadata.key=` rejecting the new key as a
  serialization option. The previous key raises.
  See [Metadata per serialization](docs/root-and-metadata.md#metadata-per-serialization).

## [0.42.0] - 2026-09-08

- **BREAKING**: Moved presenter functionality from the `:presenter` plugin to
  core, where `presenter do ... end` is the only way to define presenter methods.

  Remove `plugin :presenter` from your serializers — loading it raises
  `Plugin 'presenter' does not exist`.

  ```ruby
  class UserSerializer < Serega
    attribute :name

    presenter do
      def name
        [first_name, last_name].compact.join(" ")
      end
    end
  end
  ```

  A serializer no longer holds a presenter class of its own. Reopening
  `class Presenter` inside a serializer defines an unrelated class: no error is
  raised, its methods are never called, and attributes resolve against the raw
  object. Search your serializers for `class Presenter` and `::Presenter`.

- Fix `Can't preload` error raised when serialized objects are wrapped in a
  presenter. Presenters are unwrapped before the `preload_with` handler runs,
  so it receives the serialized objects themselves.

## [0.41.0] - 2026-09-04

- New `prepare_initial_objects` DSL — replaces the serialized objects before
  serialization starts, so a serializer can accept ids or other references and
  load the records itself. See "Prepare Initial Objects" in the README.

  ```ruby
  class UserSerializer < Serega
    # OccamsRecord — faster, low-memory, read-only records
    prepare_initial_objects { |user_ids| OccamsRecord.query(User.where(id: user_ids)).run }

    attribute :first_name
  end

  UserSerializer.to_h(["17", "42"])
  ```

  The `:preload` option needs ActiveRecord objects — when the handler returns
  anything else, preloading raises during serialization. Use batch loading for
  such records instead.

## [0.40.1] - 2026-07-29

- Documentation improvements only.

## [0.40.0] - 2026-07-28

- New `hash_access:` attribute option — reads attribute values from Hash
  records instead of calling a method. See "Serializing Hash records" in
  the README for modes, `allow_missing_key:`, and delegate support.

  ```ruby
  class UserSerializer < Serega
    config.hash_access.default_mode = :symbol           # the default
    config.hash_access.default_allow_missing_key = true # false by default

    attribute :name, hash_access: true     # reads record[:name] (config.hash_access.default_mode)
    attribute :name, hash_access: :symbol  # reads record[:name]
    attribute :name, hash_access: :string  # reads record["name"]
  end
  ```

  Delegated attributes configure hash access per step:

  ```ruby
  # reads record[:address][:city]
  attribute :city, delegate: { to: :address, to_hash_access: :symbol, hash_access: :symbol }
  ```

## [0.39.0] - 2026-07-11

- Fix `batch: <loader_name>` short form (Symbol or String) raising a TypeError
  when the attribute had no explicit `:value` option — the default batch value
  resolution now supports it:

  ```ruby
  batch(:stats) { |users| users.to_h { |user| [user.id, Stats.for(user)] } }

  attribute :stats, batch: :stats # previously required a `value:` proc
  ```

- Plugin `:presenter` — new `presenter do ... end` DSL to define presenter
  methods without reopening the `Presenter` class. The block is evaluated
  inside the serializer's own `Presenter` class; multiple blocks accumulate.
  The old way (`class UserSerializer::Presenter`) still works — it is the same
  mechanism:

  ```ruby
  class UserSerializer < Serega
    plugin :presenter

    attribute :full_name

    presenter do
      def full_name
        "#{first_name} #{last_name}"
      end
    end
  end
  ```

- **BREAKING**: an attribute block now defines a **nested serializer** instead
  of the attribute value. The block is executed in the context of a new
  serializer class, so everything available in a serializer class body can be
  used inside. The attribute value (found by name or the
  `:method`/`:value`/`:delegate`/`:const`/`:batch` option as usual) is
  serialized with this nested serializer:

  ```ruby
  attribute :statistics, method: :itself do
    attribute :likes_count
    attribute :comments_count
  end
  ```

  Defining the attribute value with a block is not supported anymore — use the
  `value: <callable>` option instead. A block that accepts parameters or
  defines no attributes raises an error explaining this. Since a block no
  longer defines a value, it can be combined with any option except
  `:serializer`.

  **Migrating to 0.39:** move the body of every attribute block that computes
  a value into the `value:` option, keeping the block parameters as-is:

  ```ruby
  # Before
  attribute :full_name do |user|
    "#{user.first_name} #{user.last_name}"
  end
  attribute :can_edit do |user, ctx|
    ctx[:current_user].admin?
  end

  # After
  attribute :full_name, value: proc { |user| "#{user.first_name} #{user.last_name}" }
  attribute :can_edit, value: proc { |user, ctx| ctx[:current_user].admin? }
  ```

  To find such attributes, search for `do |` and `{ |` blocks in your
  serializers, for example:

  ```sh
  grep -rnE "attribute.*(do|\{) \|" app/serializers
  ```

  There is no risk of missing one: every old-style block (with parameters or
  without defined attributes) raises an error at serializer definition time,
  so leftovers show up as soon as the serializer file is loaded.

- New `config.base_serializer` option and `base_serializer:` attribute option.
  A nested serializer defined with a block is a regular subclass of this base —
  usually a settings-only serializer holding plugins and configuration
  (`config.base_serializer = self` in an application base class). The
  attribute option wins over config; an error is raised when none is chosen.
  Any serializer can be used as a base — its attributes, if any, are
  serialized too. Cyclic definitions (the base transitively containing the
  same block attribute) raise an error instead of recursing forever.

- Nested serializers defined with a block get a readable label in errors and
  debug output: `UserSerializer.<statistics>`
  (`when serializing 'comments_count' attribute in UserSerializer.<statistics>`).

- Attributes with a block (nested serializers) are now treated as relations
  by the `:many` option: `many:` can be set on them (previously it raised
  "Option :many can be provided only together with :serializer or :batch
  option"), and the `explicit_many_option` plugin now requires `many:` for
  them, same as for attributes with the `:serializer` option.

- Plugin `:presenter` no longer wraps serialized objects in the Presenter
  class when it (and its inherited Presenter classes) has no custom methods —
  a bare `plugin :presenter` in a base serializer now adds no per-object
  overhead. Wrapping turns on automatically as soon as any method is defined
  on (or any module is included into / prepended to) the Presenter class, even
  after serialization already happened. New `SerializerClass.custom_presenter?`
  method tells whether objects will be wrapped. Note for batch loaders and
  value callables: they receive presenter-wrapped objects only when the
  presenter is customized; with an untouched Presenter they now receive the
  raw objects (so `object.is_a?`/`object.class` checks work again).

- New `config.auto_preload_excluded_methods` option (default `[:itself]`) —
  methods that are never auto-preloaded, as they return the serialized object
  itself and not an association. Applies to the `:method` option of attributes
  with a serializer and to the `delegate: {to: ...}` option. The `:presenter`
  plugin appends its `:__getobj__` unwrap method to the list when loaded.
  Previously `method: :itself` with `auto_preload` enabled generated a bogus
  `:itself` preload (and made `hide_by_default = :auto` hide the attribute).

- Fix Struct objects being serialized as collections. Structs are Enumerable,
  so the automatic `:many` detection treated them as multiple objects and
  serialized each member value separately. Now a Struct is serialized as a
  single object and the `many: false` workaround is not needed anymore.

- Fix Hash objects being serialized as collections of key-value pairs by
  the automatic `:many` detection. Now a Hash is serialized as a single
  object (define attribute values with the `value: <callable>` option, as
  hashes usually have no reader methods).

## [0.38.0] - 2026-07-09

- Rework the core serialization engine. Serialization now runs **level by
  level**: objects that share a serialization plan are gathered into one
  level and resolved together, then their relations form the next level. Preloads
  and batch loaders therefore run **once per level** over the whole set instead of
  per parent, which removes internal bookkeeping, **reduces allocations**, and
  **improves serialization speed**. Serialized output is unchanged.

- `many: true` given a single (non-enumerable) object now serializes it as a
  one-element array instead of raising — both as the `:many` serialization option
  and as a relation's `:many` attribute option.

- **BREAKING**: with the `:presenter` plugin, batch loaders now receive the
  presenter-wrapped objects (previously the raw objects), keeping the batch key
  consistent with the presenter — a presenter overriding the batch id method no
  longer drops the value. If a batch loader relied on receiving the raw objects
  (e.g. calling a method the presenter overrides, or using them as Hash/DB keys),
  unwrap them with `#__getobj__`.

## [0.37.2] - 2026-07-08

- Fix error attribution for batch-loaded attributes (relations, `:preload`, and
  explicit `:batch`). Their values are resolved during the batch attach phase,
  which was not wrapping failures with the
  `(when serializing '<name>' attribute in <Serializer>)` details that inline
  attributes already got. The message (and the duplicated helper that produced it)
  is now shared between the serialization walk and the batch loader, so every
  attribute reports the same way.

- Auto-batched relations and preloads no longer register a synthetic per-attribute
  loader or build an identity hash that was never read. They are marked with a
  single reserved name that the batch loader skips, so their value still comes from
  the attribute's own resolver while objects are gathered and preloads run once per
  level. No behavior change.

## [0.37.1] - 2026-07-08

- Fix `:if_value`/`:unless_value` conditions on batch-loaded attributes leaving a
  `nil` value in the result instead of omitting the key. A batch attribute reserves
  its slot in the result hash before its value is known; when a value condition then
  hid the attribute, that reserved key was left behind with a `nil` value. The
  reserved key is now removed.

## [0.37.0] - 2026-07-08

- **BREAKING**: `config.hide_by_default` no longer accepts an Array of symbols.
  The Array form (`[:preload]`, `[:batch]`, `[:preload, :batch]`) is replaced by a
  single `:auto` symbol. The motivation: attributes with `:preload` are being
  auto-converted into batch-loaded attributes (see below), so the `:preload` and
  `:batch` distinction in the hide rule became meaningless — an attribute declared
  with `:preload` would end up with a batch loader too. `:auto` collapses both into
  one semantic: hide any attribute that requires deferred or lazy loading.
  `true` and `false` are unchanged.

  ```ruby
  # Before
  config.hide_by_default = [:preload, :batch]

  # After
  config.hide_by_default = :auto
  ```

- **BREAKING**: removed the public `Serega#preloads` method. Preloads are no longer
  exposed as a hash; `:preload` is used only by the `:activerecord_preloads`
  plugin, which loads the declared associations automatically.

- **BREAKING**: the attribute `:preload_path` option has been removed. It existed
  only to steer where nested preloads attached during the old deep merge; with
  per-level preloads there is nothing to disambiguate, so it is no longer needed.

- Serialization now routes every relation through the batch mechanism, giving one
  uniform execution path. The `:activerecord_preloads` plugin loads every
  declared association once, so there are no N+1 queries, while pure-ActiveRecord
  chains keep the same query counts. `config.hide_by_default = :auto` hides the
  same attributes as before (those declared with `:preload` or `:batch`).

- Fixed: a named batch loader shared by several attributes (`batch: { use: :name }`)
  is now called once per object set instead of once per attribute.

- Add the `preload_with` serializer class method — register a handler (a block or
  a callable taking `(objects, preloads)`) that performs the eager loading for
  attributes declared with `:preload`. This is the generic loading seam: the
  `:activerecord_preloads` plugin now registers a handler built on
  `ActiveRecord::Associations::Preloader`, other ORMs can register their own,
  and a handler is not limited to ORMs at all — it can load data from any source
  and attach it to plain non-ORM objects by its own rules. The handler is
  inherited by child serializers and can be overridden per subclass.

  ```ruby
  class AppSerializer < Serega
    preload_with { |objects, preloads| MyORM.preload(objects, preloads) }
  end
  ```

- `:preload` values are now passed to the preload handler exactly as written
  (Symbol, Array, Hash, or any custom value an ORM understands) instead of being
  normalized into a nested Hash. ActiveRecord accepts these directly, so AR query
  counts are unchanged.

- **BREAKING**: `preload: true` is now rejected when the attribute is defined.
  `false`/`nil` disable preloading; any other value is a preload spec; `true` is
  neither.

- **BREAKING**: declaring `:preload` (directly or via `auto_preload`) now requires
  a `preload_with` handler on that serializer. If none is registered, serializing
  raises a clear error instead of silently preloading nothing. Loading
  `:activerecord_preloads` registers the handler for you.

## [0.36.0] - 2026-05-12

- Add `.to_data` / `#to_data` — serialize objects to Ruby `Data` value objects.
  Nested serialized relations are recursively converted to `Data` objects.
  Plugin `:root` wraps the result in an outer `Data` with root and metadata keys.
  Plugin `:if` correctly builds `Data` classes from the actually-present keys when
  conditions skip some attributes.
- **BREAKING**: Raise minimum supported Ruby version to 3.2. The `Data` class
  introduced in Ruby 3.2 is required by the new `.to_data` feature. The existing
  `.to_h` serialization continues to work as before and has no such requirement,
  but we no longer test or support older Ruby versions.

## [0.35.0] - 2026-04-30

- Plugin `:presenter` — expose serialization context inside `Presenter` via `__ctx__`

## [0.34.0] - 2026-04-29

- Replace `config.auto_hide` with `config.hide_by_default`.
  Accepts `false` (default — nothing hidden), `true` (hide all attributes),
  or an array of symbols — `[:preload]`, `[:batch]`, or `[:preload, :batch]` —
  to hide only attributes that use those options.
  Attribute-level `hide: true/false` always takes precedence over the config.

## [0.33.2] - 2026-04-05

- Allow `true` as a modifier value (e.g. `only: { users: { first_name: true, posts: { text: true } } }`)

## [0.33.1] - 2025-09-18

- Fix returned nils for batch-loaded attributes (issue was that batch-load data was fetched for unique objects only)
- Replace Proc-based value resolvers with separate classes
- Eliminate extra method calls for new value resolvers

## [0.33.0] - 2025-08-20

- Add config `batch_id_option` method to set default method to resolve batch
  value. Previously it was `:id` hardcoded value. Now `:id` is a default value.
- Raname method to add named batch loader from `.batch_loader` to `.batch`
- Remove `to_json` and `as_json` methods and config options.
  After ruby JSON gem becomes faster in
  [2.8.0 version](https://github.com/ruby/json/releases/tag/v2.8.0),
  there are no sense to keep this functionality

## [0.32.0] - 2025-08-19

- Fix issue with `auto_preload` tries to preload association by attribute name
  instead of by `method` when `method` provided

## [0.31.0] - 2025-08-19

- Fix issue with `auto_preload` tries to preload associations for attributes
  with `batch` option

## [0.30.0] - 2025-08-18

### Breaking Changes

- **BREAKING**: Configuration changes
  Added options `auto_hide` and `auto_preload`

  **Before**

  ```ruby
  plugin :preloads,
    auto_preload_attributes_with_delegate: true,
    auto_preload_attributes_with_serializer: true,
    auto_hide_attributes_with_preload: true

  plugin :batch, auto_hide: true
  ```

  **After**

  ```ruby
  config.auto_hide = true
  config.auto_preload = true

  # Or you can specify specific options that trigher auto hide or preload:
  config.auto_hide = { has_preload_option: true, has_batch_option: true }
  config.auto_preload = { has_serializer_option: true, has_delegate_option: true }
  ```

- **BREAKING**: Removed `batch` plugin. There are new functionality called `batch loaders`
  integrated to core that replaces batch plugin.

  **Before**

  ```ruby
  attribute :foo, batch: { loader: FooLoader, id_method: :id }
  ```

  **After**

  ```ruby
  attribute :foo, batch: FooLoader                # id: :id (by default)
  attribute :foo, { use: FooLoader, id: :foo_id } # id: :foo_id
  attribute :foo, FooLoader, value: proc { |obj, batches:| batches[:foo][obj.id] } # custom value to resolve batch
  ```

- **BREAKING**: Moved preloads functionality from `:preloads` plugin to core.
  The `:preloads` plugin is no longer needed and should be removed from your
  serializers.

## [0.21.0] - 2024-11-19

- Allow to provide modifiers and serialization options as strings. Only symbols
  were allowed previously.

- Test compatibility with ActiveRecord 8.0.

## [0.20.1] - 2024-02-25

- Fix issue with :if plugin used together with :batch plugin.
  We kept `key => nil` attribute when key should have been skipped
  because of :if_value or :unless_value option

## [0.20.0] - 2023-12-29

- Validate plugins options keys
- Add additional methods to Serega::AttributeNotExist:

   - `#serializer` Shows current serializer;
   - `#attributes` Lists not existing attributes.

- Fix extra allocations by replacing forwardable methods with plain ruby methods

## [0.19.0] - 2023-12-17

- Added :default option for attributes. The `default` option value will replace
  nils. Also we will use empty array as a default when `many: true` is
  specified without custom :default option
- Remove :batch plugin :default option. It can be replaced with the new global
  :default option.

## [0.18.0] - 2023-11-11

- Rename batch plugin option `key` to `id_method`.
- Rename batch plugin init option `default_key` to `id_method`.
  Now it can be callable object
- Rename batch plugin config option `default_key` to `id_method`.
  Now it can be callable object

```ruby
class SomeSerializer < Serega
  # previously it was `default_key: :id`
  plugin :batch, id_method: :id

  # previously it was `config.batch.default_key = :id`
  config.batch.id_method = :id

  # previously it was `attribute :other, batch: {key: :other_id, loader: ...}`
  attribute :other, batch: {id_method: :other_id, loader: OtherLoader}
end
```

- Require named batch loaders to be defined before usage

```ruby
class AppSerializer < Serega
  plugin :batch, id_method: :id

  # Define named loader first
  config.batch.define(:posts_comments_counter) do |post_ids|
    Comment.where(post_id: post_ids).group(:post_id).count
  end
end

class PostSerializer < AppSerializer
  # Use it later
  attribute :comments_count, batch: { loader: :posts_comments_counter }
end
```

## [0.17.0] - 2023-11-03

- Allow to provide callable/lambdas objects with 0-2 args as attribute :value
  object
- Allow to provide callable/lambdas with 0-2 args format in :formatters plugin
- Allow to provide callable/lambdas with 0-2 args as :if plugin options
- Allow to provide callable/lambdas with 0-3 args as :batch plugin options
- Allow to provide callable :const and :value options to meta_attributes
  of `:metadata` plugin

```ruby
# Attributes with callable classes
attribute :email, value: EmailFetcher
attribute :email, if: EmailPolicy
attribute :email, batch: {key: EmailKeyFetcher, loader: EmailBatchLoader }
attribute :email, format: EmailFormatter
```

## [0.16.0] - 2023-10-15

- Add :depth_limit plugin that helps to secure from malicious queries that
  require to serialize too much or from accidental serializing of objects with
  cyclic relations
- Add :camel_case plugin to automatically transform attribute keys to camelCase
- Rename attribute option `:key` to `:method`
- Rename attribute `:delegate` sub-option `:key` to `:method`
- Validate there are no extra `:delegate` sub-options

## [0.15.0] - 2023-08-13

- Add validation that option :many can only be added only together with :serializer
  or :batch options, it is useless without them

- Remove :openapi plugin. It was wrong place to add this plugin.
  Serializers should be good at one thing - serialization.
  Serializers classes just don't know all needed context to build good schema.
  You can use this gist as an example how to build OpenAPI schema for Serega
  serializer for ActiveRecord objects: <https://gist.github.com/aglushkov/60e3ac1525a940cc6a144c92822556e5>

## [0.14.0] - 2023-07-24

- Add :explicit_many_option plugin
- Add '.openapi_properties' method to specify openapi_properties
- Remove :openapi attribute option from :openapi plugin (replaced with openapi_properties)

## [0.13.0] - 2023-07-20

- Add :openapi gem that helps to construct OpenAPI schema for serializer.
  It can help to construct response schemas and use with some OpenAPI tools
  (for example with rswag gem). Look at README for more information

## [0.12.0] - 2023-07-10

- Fix issue <https://github.com/aglushkov/serega/issues/85>
  With this issue fixed we now require to provide `:preload_path` attribute
  option when preloaded more than one association. Before this change we preload
  nested associations only to the latest specified association. Please see
  README `preload` plugin section for more details.

## [0.11.2] - 2023-04-30

- Raise meaningful error when :batch plugin not enabled for root serializer.
  Workaround for issue <https://github.com/aglushkov/serega/issues/94> - it is
  not a bug, it is how `batch` plugin works.

```ruby
# Before:
# => NoMethodError:
#    undefined method get for nil:NilClass in
#    remember_key_for_batch_loading method
#
# After:
# => Serega::SeregaError:
#    Plugin :batch must be added to current serializer (#{current_serializer})
#    to load attributes with :batch option in nested serializer
#    (#{nested_serializer})
#
```

## [0.11.1] - 2023-04-25

- Fix :default_key batch plugin option was set to nil when defined as
  `plugin :batch, default_key: :id`

## [0.11.0] - 2023-04-24

### Breaking changes

- Rename `SeregaMap` class to `SeregaPlan` and `SeregaMapPoint` to `SeregaPlanPoint`
- Rename config option from `max_cached_map_per_serializer_count` to
  `max_cached_plans_per_serializer_count`
- Rename config method from `config.batch_loaders` to `config.batch.loaders`
- Rename config method from `config.batch_loaders.define` to `config.batch.define`

### Improvements

- Add config method `config.batch.auto_hide=(bool)` to automatically mark as
  hidden attributes having :batch option
- Allow to define :batch plugin with :auth_hide option
- Allow to define :batch plugin with :default_key option

```ruby
class SomeSerializer < Serega
  plugin :batch, auto_hide: true, default_key: :id

  # or
  plugin :batch
  config.batch.auto_hide = true
  config.batch.default_key = :id
end
```

- Add `config.delegate_default_allow_nil=(bool)` config option to specify
  default behavior when delegated object is nil. By default it is `false`

```ruby
class SomeSerializer < Serega
  config.delegate_default_allow_nil = true
end
```

## [0.10.0] - 2023-03-28

- Less strict attribute name format. Allow attribute names to include chars
  "\_", "-" and "~". They can be added as first or last characters also.
- Allow to disable attribute name format check globally or per-serializer via:

```ruby
Serega.config.check_attribute_name = false

class SomeSerializer < Serega
  config.check_attribute_name = false
end
```

- Added comments in code about where each methods extended
- Allow to load :if plugin and :batch plugin in any order
- Less objects allocations when parsing string modifiers

## [0.9.0] - 2023-03-23

- Plugin `:if` was added, look at README.md for all options and examples.
- Plugin `:hide_nil` was removed, but it can be replaced by plugin `:if`

```ruby
# previously
plugin :hide_nil
attribute :email, hide_nil: true

# now
plugin :if
attribute :email, unless_value: :nil?
```

## [0.8.3] - 2023-02-14

- Allow to call serialize methods with `nil` as options

```ruby
  UserSerialzier.to_h(user, nil) # same as UserSerialzier.to_h(user)
  UserSerialzier.new(nil).to_h(user, nil)  # same as UserSerialzier.new.to_h(user)
```

- Optimize allocations
- Add documentation coverage checks in RELEASE.md
- Add allocate_stats gem to easily check extra allocations

## [0.8.2] - 2022-12-20

- Show current serializer and attribute when NoMethodError happens
- Fix auto preload, that should not be added for attributes with
  :serializer and :batch options

## [0.8.1] - 2022-12-11

- Change requested fields validation message. Now we return all not existing
  fields instead of first one.

## [0.8.0] - 2022-12-09

- Add `:key` option to `:delegate` option. Remove possibility to add top-level
  `:key` option together with `:delegate` option

```ruby
  # BEFORE
  attribute :is_presale, delegate: { to: :product }, key: :presale?

  # NOW
  attribute :is_presale, delegate: { to: :product, key: :presale? }
```

## [0.7.0] - 2022-12-08

- Root plugin now does not symbolize provided root key
- Root plugin now allows to provide `nil` root to skip adding root
- Metadata and context_metadata plugins now raise error if root plugin was not
  added before manually
- Metadata and context_metadata not added if root is nil
- More documentation with yardoc
- Require :preloads plugin to be added manually before :activerecord_preloads

## [0.6.1] - 2022-12-03

- Fix `presenter` plugin was not working for nested serializers
- Fix issue with not auto-preloaded relations when using #call method
- Remove SeregaSerializer class, moved its functionality to Serega#serialize
  method

## [0.6.0] - 2022-12-01

- Make batch loader to accept current point instead of nested points as 3rd
  parameter.

  It becomes easier to find preloads by asking `point.preloads`

## [0.5.2] - 2022-11-21

- Change gem description again

## [0.5.1] - 2022-11-21

- Change gem summary, description, changelog link
- Fix README links

## [0.5.0] - 2022-11-21

- Add plugin :batch for batch loading

```ruby
  class PostSerializer < Serega
    plugin :batch

    # Define batch loader via callable class, it must accept three args
    # (keys, context, nested_attributes)
    attribute :comments_count,
      batch: { key: :id, loader: PostCommentsCountBatchLoader, default: 0}

    # Define batch loader via Symbol, later we should define this loader via
    # config.batch_loaders.define(:posts_comments_counter) { ... }
    attribute :comments_count,
      batch: { key: :id, loader: :posts_comments_counter, default: 0}

    # Define batch loader with serializer
    attribute :comments,
      serializer: CommentSerializer,
      batch: { key: :id, loader: :posts_comments, default: []}

    # Resulted block must return hash like { key => value(s) }
    config.batch_loaders.define(:posts_comments_counter) do |keys|
      Comment.group(:post_id).where(post_id: keys).count
    end

    # We can return objects that will be automatically serialized if attribute
    # defined with :serializer
    #
    # Parameter `context` can be used when loading batch
    # Parameter `points` can be used to find nested attributes that will be serialized
    config.batch_loaders.define(:posts_comments) do |keys, context, points|
      Comment.where(post_id: keys).where(is_spam: false).group_by(&:post_id)
    end
  end
```

## [0.4.0] - 2022-09-20

- Allow to provide formatters config when adding `formatters` plugin

```ruby
  plugin :formatters, formatters: {
    iso8601: ->(value) { time.iso8601.round(6) },
    on_off: ->(value) { value ? 'ON' : 'OFF' },
    money: ->(value) { value.round(2) }
  }
```

## [0.3.0] - 2022-08-10

- Use Oj JSON adapter by default if Oj is loaded. We use `mode: :compat` when
  serializing objects. Config can still be overwritten:

```ruby
 config.to_json = proc { |data| Oj.dump(mode: :strict) }
 config.from_json = proc { |json| Oj.load(json) }
```

- We can now access config options through methods instead of hash keys

```ruby
# Shows enabled plugins
config.plugins

# Shows allowed options keys when initiating serializer
config.initiate_keys

# Shows allowed options keys when adding new attribute
config.attribute_keys

# Shows allowed options keys when serializing object with
 #call, #to_h, #to_json, #as_json methods
config.serialize_keys

# Shows value of check_initiate_params option. Default is true
config.check_initiate_params

# Changes check_initiate_params option. When value is false - it skips invalid
# initiate options and values
config.check_initiate_params=(bool_value)

# Shows count of cached maps per serializer. Default is 0
config.max_cached_map_per_serializer_count

# Changes count of cached maps
config.max_cached_map_per_serializer_count=(int_value)

# Returns Proc that is used to generate JSON. By default uses `JSON.dump` method
config.to_json

# Changes proc to generate JSON.
config.to_json=(proc_value)

# Returns Proc that is used to parse JSON. By default uses `JSON.load` method
config.from_json

# Changes proc to parse JSON.
config.from_json=(proc_value)

# With context_metadata plugin:
# Key used to add metadata. By default it is :meta
config.context_metadata.key

# Changes key used to add context_metadata
config.context_metadata.key=(value)

# With formatters plugin:
# Add formatters
config.formatters.add(key => proc_value)

# With metadata plugin:
# Shows allowed attributes keys when adding meta_attribute
config.metadata.attribute_keys

# With preloads plugin:
# Shows this config value. Default is false
config.preloads.auto_preload_attributes_with_delegate

# Shows this config value. Default is false
config.preloads.auto_preload_attributes_with_serializer

# Shows this config value. Default is false
config.preloads.auto_hide_attributes_with_preload

# Changes value
config.preloads.auto_preload_attributes_with_delegate=(bool)

# Changes value
config.preloads.auto_preload_attributes_with_serializer=(bool)

# Changes value
config.preloads.auto_hide_attributes_with_preload=(bool)

# With root plugin
# Shows current root config value. By default it is `{one: "data", many: "data"}`
config.root

# Changes root values.
config.root=(one:, many:)

# Shows root value used when serializing single object
config.root.one

# Shows root value used when serializing multiple objects
config.root.many

# Changes root value for serializing single object
config.root.one=(value)

# Changes root value for serializing multiple objects
config.root.many=(value)
```

- Added `from_json` config method that is used in `#as_json` result.
  It can be overwritten this way:

```ruby
config.from_json = proc {...}
```

- Configured branch coverage checking

- Disabling caching of serialized attributes maps by default. This can be
  reverted with `config.max_cached_map_per_serializer_count = 50`

- Refactor validations. Remove `validate_modifiers` plugin. Modifiers are now
  validated by default. This can be changed globally with config option
  `config.check_initiate_params = false`. Or we can skip validation per
  serialization

```ruby
SomeSerializer.
  (obj, only: ..., :with: ..., except: ..., check_initiate_params: false)
```

## [0.2.0] - 2022-08-01

- Remove `.relation` DSL method for simplicity. Just use
  `attribute :foo, serializer: Foo`. Method can be added back manually:

```ruby
  class Serega
    def self.relation(name, serializer:, **opts, &block)
      attribute(name, serializer: serializer, **opts, &block)
    end
  end
```

- Add config option for `:preload` plugin -
  `auto_preload_attributes_with_delegate`

```ruby
# Setup:
class Serega
  plugin :preload, auto_preload_attributes_with_delegate: true

  # or
  plugin :preload
  config[:preload][:auto_preload_attributes_with_delegate] = true
end
```

- Add option :delegate when defining attributes. Examples:

```ruby
  attribute :comments_count,
    delegate: { to: :user_stat }

  attribute :address_line_1, key: :line_1,
    delegate: { to: :address, allow_nil: true }
```

- Prohibit to use option :preload together with option :const (#23)

- Rename constants. Add prefix Serega for come classes.
  Previously in applications that use same class names this classes have to be
  defined with two colons "::".

   - Serega::Attribute -> Serega::SeregaAttribute
   - Serega::Convert -> Serega::SeregaConvert
   - Serega::ConvertItem -> Serega::SeregaConvertItem
   - Serega::Error -> Serega::SeregaError
   - Serega::Helpers -> Serega::SeregaHelpers
   - Serega::Map -> Serega::SeregaMap
   - Serega::Utils -> Serega::SeregaUtils
   - Serega::Validations -> Serega::SeregaValidations

## [0.1.5] - 2022-07-27

- Added config option `config[:preloads][:auto_hide_attributes_with_preload]`
  to `preloads` plugin. By default it is `false`.

- Plugin `validate_modifiers` now raises `Serega:AttributeNotExist` error when
  requested attribute not exists

- Change `preloads` plugin config option
  `config[:preloads][:auto_preload_relation] = true` to
  `config[:preloads][:auto_preload_attributes_with_serializer] = false`,
  so now there are no surprises where this preloads come from.

## [0.1.4] - 2022-07-25

- Fix context_metadata plugin error

```ruby
  wrong number of arguments (given 2, expected 1)
```

## [0.1.3] - 2022-07-25

- Fix activerecord_preloads plugin error

```ruby
  wrong number of arguments (given 2, expected 1)
```

## [0.1.2] - 2022-07-24

- Added :const attribute option to specify attribute with constant value

- Added `.call` and `#call` methods same as `.to_h` and `#to_h`. New methods
  were added as when we can serialize list of objects the result will be array,
  so `to_h` is a bit confusing

## [0.1.1] - 2022-07-13

- Fix validation and README docs about attribute option `:key`.
  Previously we validate option :method instead

## [0.1.0] - 2022-07-07

- Initial public release ([@aglushkov][])

[@aglushkov]: https://github.com/aglushkov
