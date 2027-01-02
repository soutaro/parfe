# frozen_string_literal: true

# Takes the place of `rbs/types` of the gem: the classes of the port, with what the callers of the gem expect of them
# and Parfe does not write

require_relative "type_name"

module RBS
  module Types
    # `free_variables` without a set
    module NewSet
      def free_variables(set = Set.new)
        super(set)
      end
    end

    # `each_type` and `map_type` without a block
    module Enumerators
      def each_type(&block)
        block ? super : enum_for(:each_type)
      end

      def map_type(&block)
        block ? super : enum_for(:map_type)
      end
    end

    # `each_param` without a block
    module ParamEnumerator
      def each_param(&block)
        block ? super : enum_for(:each_param)
      end
    end

    module Bases
      module Base
        def to_json(state = nil)
          { class: to_s.to_sym, location: location }.to_json(state)
        end
      end

      [Bool, Void, Any, Nil, Top, Bottom, Self, Instance, Class].each do |type|
        type.prepend NewSet, Enumerators
      end
    end

    class Variable
      prepend NewSet, Enumerators

      # The variables that `fresh` has made
      @count = 0

      def self.fresh(v = :T)
        @count += 1
        new(name: :"#{v}@#{@count}", location: nil)
      end

      def to_json(state = nil)
        { class: :variable, name: name, location: location }.to_json(state)
      end
    end

    class ClassSingleton
      prepend NewSet, Enumerators

      def to_json(state = nil)
        { class: :class_singleton, name: name, args: args, location: location }.to_json(state)
      end
    end

    class Interface
      prepend NewSet, Enumerators

      def to_json(state = nil)
        { class: :interface, name: name, args: args, location: location }.to_json(state)
      end
    end

    class ClassInstance
      prepend NewSet, Enumerators

      def to_json(state = nil)
        { class: :class_instance, name: name, args: args, location: location }.to_json(state)
      end
    end

    class Alias
      prepend NewSet, Enumerators

      def to_json(state = nil)
        { class: :alias, name: name, args: args, location: location }.to_json(state)
      end
    end

    class Tuple
      prepend NewSet, Enumerators

      def to_json(state = nil)
        { class: :tuple, types: types, location: location }.to_json(state)
      end
    end

    class Record
      prepend NewSet, Enumerators

      # `Record.new` of the gem takes the types of the required keys, or those of all the keys, as a hash. The parser
      # calls `initialize` without `new`.
      module Fields
        def initialize(all_fields: nil, fields: nil, field_list: nil, location:)
          given = [all_fields, fields, field_list].compact
          raise ArgumentError, "only one of `:fields` or `:all_fields` is required" unless given.size == 1

          field_list ||=
            if fields
              fields.map { |key, type| Field.new(key: key, type: type, required: true) }
            else
              all_fields.map { |key, (type, required)| Field.new(key: key, type: type, required: required) }
            end
          super(field_list: field_list, location: location)
        end
      end

      prepend Fields

      def to_json(state = nil)
        { class: :record, fields: fields, optional_fields: optional_fields, location: location }.to_json(state)
      end
    end

    class Optional
      prepend NewSet, Enumerators

      def to_json(state = nil)
        { class: :optional, type: type, location: location }.to_json(state)
      end
    end

    class Union
      prepend NewSet, Enumerators

      def to_json(state = nil)
        { class: :union, types: types, location: location }.to_json(state)
      end
    end

    class Intersection
      prepend NewSet, Enumerators

      def to_json(state = nil)
        { class: :intersection, types: types, location: location }.to_json(state)
      end
    end

    class Function
      prepend NewSet, Enumerators, ParamEnumerator

      class Param
        # `map_type` without a block
        module Enumerator
          def map_type(&block)
            block ? super : enum_for(:map_type)
          end
        end

        prepend Enumerator

        def to_json(state = nil)
          { type: type, name: name }.to_json(state)
        end
      end

      class ForwardingParam
        def to_json(state = nil)
          {}.to_json(state)
        end
      end

      # `Function.new` of the gem takes the parameters of the required keywords and those of the optional keywords as
      # two hashes, and so do `update` and `with`, which make the function with `new`: the keywords of the function
      # are those of the first hash and then those of the second. The parser calls `initialize` without `new`.
      module Keywords
        def initialize(keyword_list: nil, required_keywords: nil, optional_keywords: nil, **fields)
          if required_keywords || optional_keywords
            required_keywords ||= Keywords.params(keyword_list || [], true)
            optional_keywords ||= Keywords.params(keyword_list || [], false)
            keyword_list =
              required_keywords.map { |name, param| Keyword.new(name: name, param: param, required: true) } +
              optional_keywords.map { |name, param| Keyword.new(name: name, param: param, required: false) }
          end
          raise ArgumentError, "missing keywords: :required_keywords, :optional_keywords" unless keyword_list

          super(keyword_list: keyword_list, **fields)
        end

        def self.params(keyword_list, required)
          keyword_list.select { |keyword| keyword.required == required }.to_h { |keyword| [keyword.name, keyword.param] }
        end
      end

      prepend Keywords

      # The function with other values of the fields that are given
      def update(**fields)
        with(**fields)
      end

      def to_json(state = nil)
        {
          required_positionals: required_positionals,
          optional_positionals: optional_positionals,
          rest_positionals: rest_positionals,
          trailing_positionals: trailing_positionals,
          required_keywords: required_keywords,
          optional_keywords: optional_keywords,
          rest_keywords: rest_keywords,
          forwarding: forwarding,
          return_type: return_type
        }.to_json(state)
      end
    end

    class UntypedFunction
      prepend NewSet, Enumerators, ParamEnumerator

      def update(**fields)
        with(**fields)
      end

      def to_json(state = nil)
        { return_type: return_type }.to_json(state)
      end
    end

    class Block
      # `required` of the gem is true of any value but nil and false
      module Required
        def new(type:, required:, self_type: nil, location: nil)
          super(type: type, required: required ? true : false, self_type: self_type, location: location)
        end
      end

      singleton_class.prepend Required

      def to_json(state = nil)
        { type: type, required: required, self_type: self_type }.to_json(state)
      end
    end

    class Proc
      prepend NewSet, Enumerators

      def to_json(state = nil)
        { class: :proc, type: type, block: block, location: location, self_type: self_type }.to_json(state)
      end
    end

    class Literal
      prepend NewSet, Enumerators

      def to_json(state = nil)
        { class: :literal, literal: literal.inspect, location: location }.to_json(state)
      end

      TABLE = {
        "\\a" => "\a",
        "\\b" => "\b",
        "\\e" => "\033",
        "\\f" => "\f",
        "\\n" => "\n",
        "\\r" => "\r",
        "\\s" => " ",
        "\\t" => "\t",
        "\\v" => "\v",
        "\\\"" => "\"",
        "\\\'" => "'",
        "\\\\" => "\\",
        "\\" => ""
      }

      def self.unescape_string(string, is_double_quote)
        if is_double_quote
          string.gsub!(/\\([0-9]{1,3})/) { ($1 || "").to_i(8).chr }
          string.gsub!(/\\x([0-9a-f]{1,2})/) { ($1 || "").to_i(16).chr }
          string.gsub!(/\\u([0-9a-fA-F]{4})/) { ($1 || "").to_i(16).chr(Encoding::UTF_8) }
          string.gsub!(/\\[abefnrstv"'\\]?/, TABLE)
          string
        else
          string.gsub!(/\\['\\]/, TABLE)
          string
        end
      end
    end
  end
end
