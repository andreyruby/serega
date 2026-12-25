# frozen_string_literal: true

class Serega
  #
  # Named batch loader. Loads values of many objects in one call.
  #
  class SeregaBatchLoader # :nodoc:
    # Batch loader name
    attr_reader :name

    # Batch loader block
    attr_reader :block

    # Initializes new batch loader
    def initialize(name:, block:, presenter: true)
      SeregaValidations::CheckBatchLoaderParams.new(name, block, presenter).validate

      @name = name.to_sym
      @block = block
      @presenter = presenter
      @signature = SeregaUtils::MethodSignature.call(block, pos_limit: 2, keyword_args: [:ctx])
    end

    # Whether the loader gets the objects wrapped in the presenter, when the
    # plan has one, or the original objects
    def presenter?
      @presenter
    end

    # Loads values for objects
    def load(objects, context)
      case signature
      when "1" then block.call(objects)
      when "2" then block.call(objects, context)
      else block.call(objects, ctx: context) # "1_ctx"
      end
    end

    private

    # Batch loader block signature
    attr_reader :signature
  end
end
