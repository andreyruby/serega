# frozen_string_literal: true

class Serega
  #
  # Prepares provided attribute options
  #
  class SeregaAttributeNormalizer # :nodoc:
    # Value of a lazy instance variable that is not prepared yet. The
    # prepared value can be nil or false.
    UNPREPARED = Object.new.freeze
    private_constant :UNPREPARED

    # Attribute initial params
    attr_reader :init_name, :init_opts, :init_block

    # Instantiates attribute options normalizer. The readers prepare their
    # values lazily and call each other in an order that depends on the
    # options, thus every instance variable is declared here, and objects
    # of this class share one shape.
    def initialize(serializer_class, initials)
      @serializer_class = serializer_class
      @init_name = initials[:name]
      @init_opts = initials[:opts]
      @init_block = initials[:block]
      @name = nil
      @key = nil
      @method_name = nil
      @value_block = nil
      @value_block_signature = nil
      @batch_loaders = nil
      @hide = UNPREPARED
      @many = UNPREPARED
      @serializer = UNPREPARED
      @default = UNPREPARED
      @preloads = UNPREPARED
      @batch_option = UNPREPARED
    end

    # Attribute name, the serialized key as a Symbol
    def name
      @name ||= key.to_sym
    end

    # Serialized key, the name changed by `config.key_transform`
    def key
      @key ||= prepare_key
    end

    # Symbolized initial attribute method name
    def method_name
      @method_name ||= prepare_method_name
    end

    # Combines all options to return single block that will be used to find
    # attribute value during serialization
    def value_block
      @value_block ||= prepare_value_block
    end

    # Detects value block parameters signature
    def value_block_signature
      @value_block_signature ||= SeregaUtils::MethodSignature.call(value_block, pos_limit: 2, keyword_args: [:ctx])
    end

    # Shows if attribute is specified to be hidden
    def hide
      return @hide unless UNPREPARED.equal?(@hide)

      @hide = prepare_hide
    end

    # Shows if attribute is specified to be a one-to-many relationship
    def many
      return @many unless UNPREPARED.equal?(@many)

      @many = prepare_many
    end

    # Shows specified attribute serializer
    def serializer
      return @serializer unless UNPREPARED.equal?(@serializer)

      @serializer = prepare_serializer
    end

    # Preset definition of the :preset, :only, :with and :except options of
    # a relation, nil without these options
    def selection
      preset, only, with, except = init_opts.values_at(:preset, :only, :with, :except)
      return unless preset || only || with || except

      SeregaPlan::Presets.definition(preset, only, with, except)
    end

    # Shows the default attribute value. It is a value that replaces found nils.
    #
    # When custom :default is not specified, we set empty array as default when `many: true` specified
    def default
      return @default unless UNPREPARED.equal?(@default)

      @default = prepare_default
    end

    # Preloads declared for this attribute, passed through as provided.
    def preloads
      return @preloads unless UNPREPARED.equal?(@preloads)

      @preloads = prepare_preloads
    end

    # Shows specified batch loaders names
    def batch_loaders
      @batch_loaders ||= prepare_batch_loaders
    end

    # Batch loader given directly as the :batch option. It is named after the
    # attribute and belongs to the attribute only.
    def inline_batch_loader
      batch = batch_option
      return unless batch&.inline?

      SeregaBatchLoader.new(name: name, block: batch.use, presenter: batch.presenter != false)
    end

    # The :if, :unless, :if_value and :unless_value conditions, nil without
    # conditions
    def conditions
      conditions = init_opts.slice(:if, :unless, :if_value, :unless_value)
      conditions unless conditions.empty?
    end

    # Formatter of the :format option. A Symbol option is the name of a
    # formatter defined with `Serega.formatter`.
    def formatter
      format = init_opts[:format]
      return unless format

      format.is_a?(Symbol) ? @serializer_class.formatters.fetch(format) : SeregaFormatters.build(format)
    end

    private

    def prepare_key
      transform = @serializer_class.config.key_transform
      name = init_name.to_sym
      return name unless transform
      return SeregaUtils::CamelCase.call(name) if transform == :camel_case

      key = transform.call(name)
      return key if key.is_a?(Symbol)
      return -key if key.is_a?(String)

      raise SeregaError, "config.key_transform must return a Symbol or a String, #{key.inspect} returned for #{name.inspect}"
    end

    def prepare_value_block
      prepare_callable_block \
        || prepare_const_block \
        || prepare_delegate_block \
        || prepare_batch_loader_block \
        || prepare_keyword_block
    end

    def prepare_hide
      # Return provided directly value
      hide = init_opts[:hide]
      return hide if (hide == true) || (hide == false)

      hide_setting = config.hide_by_default
      return true if hide_setting == true
      return true if hide_setting == :auto && preload_or_batch?

      # Return nil for undefined value which means "not hide" but allows
      # to change this value by plugins
      nil
    end

    # The `hide_by_default = :auto` criterion: hide attributes that fetch extra
    # data on demand — those declared with `:preload` or an explicit `:batch`.
    #
    # This is intentionally narrower than a "goes through the batch mechanism"
    # check: a plain relation (`serializer:` without `:preload`) is
    # batch-processed too, but it only serializes an already-loaded nested
    # object, so it stays visible by default.
    def preload_or_batch?
      !!(preloads || init_opts.key?(:batch))
    end

    def config
      @serializer_class.config
    end

    def prepare_many
      init_opts[:many]
    end

    def prepare_serializer
      block = init_block
      return init_opts[:serializer] unless block

      AttributeNormalizers::Block.call(@serializer_class, name, block, init_opts[:base_serializer])
    end

    def prepare_method_name
      (init_opts[:method] || init_name).to_sym
    end

    def prepare_callable_block
      callable = init_opts[:value]
      callable && AttributeValueResolvers::Callable.new(callable)
    end

    def prepare_const_block
      return unless init_opts.key?(:const)

      AttributeValueResolvers::Const.new(init_opts[:const])
    end

    def prepare_keyword_block
      AttributeNormalizers::HashAccess.call(init_opts[:hash_access], method_name, config.hash_access)
    end

    # Reads the value from the loaded batch of the only batch loader
    def prepare_batch_loader_block
      batch = batch_option
      return unless batch

      AttributeValueResolvers::Batch.new(batch_loaders.first, batch.id || config.batch_id_option)
    end

    # Batch loader names whose loaded data this attribute's value needs. An
    # attribute without the :batch option has none.
    def prepare_batch_loaders
      batch = batch_option
      return FROZEN_EMPTY_ARRAY unless batch

      batch.loader_names
    end

    # The parsed :batch option, `nil` without it
    def batch_option
      return @batch_option unless UNPREPARED.equal?(@batch_option)

      batch = init_opts[:batch]
      @batch_option = batch && AttributeNormalizers::Batch.new(batch, name)
    end

    def prepare_default
      init_opts.fetch(:default) { many ? FROZEN_EMPTY_ARRAY : nil }
    end

    def prepare_delegate_block
      delegate = init_opts[:delegate]
      return unless delegate

      AttributeNormalizers::Delegate.call(delegate, method_name, config)
    end

    def prepare_preloads
      relation = !serializer.nil?
      AttributeNormalizers::Preloads.call(init_opts, relation, method_name, config)
    end
  end
end
