# frozen_string_literal: true

class Serega
  class SeregaPlan # :nodoc:
    #
    # One attribute in a plan, with the child plan of a relation
    #
    class Point # :nodoc:
      # Link to current plan this point belongs to
      attr_reader :plan

      # Shows current attribute
      attr_reader :attribute

      # Attribute `name`
      attr_reader :name

      # Attribute `key`, the key of the serialized Hash
      attr_reader :key

      # Preloads of the point, given by the selection
      attr_reader :preloads

      # Shows child plan if exists
      attr_reader :child_plan

      # Whether the relation values of a class are collections, for a point
      # with a child plan
      attr_reader :collection_classes

      # Initializes plan point. A point with a child selection gets a child
      # plan of it.
      def initialize(plan, attribute, preloads, child_selection)
        @plan = plan
        @attribute = attribute
        @name = attribute.name
        @key = attribute.key
        @preloads = preloads
        @child_plan = child_selection ? SeregaPlan.new(child_selection, self) : nil
        @collection_classes = @child_plan ? {}.compare_by_identity : nil
      end

      # Attribute names from the root plan down to this point
      def path
        names = [name]
        point = self
        names.unshift(point.name) while (point = point.plan.parent_plan_point)
        names
      end

      # Attribute `many` option, or `config.many` of the relation serializer
      # when the attribute has no `many` option
      def many
        many = attribute.many
        return many unless many.nil? && @child_plan

        @child_plan.serializer_class.config.many
      end

      # Whether a nil relation value serializes as `[]`: `config.many` of
      # the relation serializer is true, and the attribute has neither the
      # `:many` nor the `:default` option
      def nil_as_empty_list?
        attribute.many.nil? && many == true && !attribute.initials[:opts].key?(:default)
      end

      # Attribute `batch_loaders`
      def batch_loaders
        attribute.batch_loaders
      end

      # Batch loader with the name: the inline loader of the attribute, or
      # the named loader of the serializer
      def batch_loader(name)
        attribute.inline_batch_loader || plan.serializer_class.batch_loaders[name]
      end

      # Attribute `conditional?`
      def conditional?
        attribute.conditional?
      end
    end
  end
end
