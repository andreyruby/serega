# frozen_string_literal: true

class Serega
  module SeregaValidations # :nodoc:
    #
    # Batch loader parameters validators
    #
    class CheckBatchLoaderParams # :nodoc:
      # Validated batch_loader name
      attr_reader :name

      # Validated batch_loader value or block
      attr_reader :batch_loader

      # Validated presenter option
      attr_reader :presenter

      # Instantiates batch loader params checker
      def initialize(name, batch_loader, presenter)
        @name = name
        @batch_loader = batch_loader
        @presenter = presenter
      end

      # Checks batch loader parameters
      def validate
        check_name
        check_loader
        check_presenter
      end

      private

      def check_name
        raise SeregaError, name_type_error if !name.is_a?(Symbol) && !name.is_a?(String)
      end

      def check_loader
        check_batch_loader_type
        check_batch_loader_args
      end

      def check_batch_loader_type
        raise SeregaError, type_error if !batch_loader.is_a?(Proc) && !batch_loader.respond_to?(:call)
      end

      def check_batch_loader_args
        signature = SeregaUtils::MethodSignature.call(batch_loader, pos_limit: 2, keyword_args: [:ctx])
        raise SeregaError, arguments_error unless %w[1 2 1_ctx].include?(signature)
      end

      def check_presenter
        Utils::CheckOptIsBool.call({presenter: presenter}, :presenter)
      end

      def name_type_error
        "Batch loader name must be a Symbol or String"
      end

      def type_error
        "Batch loader value must be a Proc or respond to #call"
      end

      def arguments_error
        <<~ERR.strip
          Batch loader arguments should have one of this signatures:
          - (objects)       # one argument
          - (objects, ctx)  # two arguments, the second is the context
          - (objects, ctx:) # one argument and the :ctx keyword argument
        ERR
      end
    end
  end
end
