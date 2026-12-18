# frozen_string_literal: true

module Arerd
  # What the diagram shows about the columns of one model: key markers
  # (PK / FK / UK) and notes (nullable / indexed).
  class Entity
    attr_reader :model

    def initialize(model)
      @model = model
    end

    def columns
      model.columns
    end

    # The attribute type. Columns of a type Active Record does not map have no
    # type; their SQL type is turned into a Mermaid-safe token instead
    # (letters, digits and "_", not starting with a digit or a key marker), e.g.
    # "geometry(4326)" -> "geometry_4326".
    def type(column)
      return column.type.to_s if column.type

      token = column.sql_type.to_s.gsub(/[^A-Za-z0-9_]+/, "_").gsub(/\A_+|_+\z/, "")
      return "unknown" if token.empty?

      (token.match?(/\A[0-9]/) || token.match?(KEY_MARKER_NAME)) ? "_#{token}" : token
    end

    # Names Mermaid accepts as attribute names: a letter or "_", then
    # letters, digits, "_", "-" and ".". A space or a leading digit breaks
    # the whole diagram, and quoting the name does not help.
    # Of the letters, Mermaid rejects only "ª" and "º" (checked over the
    # whole Basic Multilingual Plane).
    MERMAID_NAME = /\A(?![ªº])[\p{L}_](?:(?![ªº])[\p{L}\p{M}\p{Nd}_.-])*\z/

    # Mermaid reads PK, FK and UK (in any case) as key markers wherever they
    # stand, unless an ASCII letter, digit or "_" follows ("PKG" and "pk_id"
    # are names, "pk", "pk-x" and "pké" are not), so a column named like
    # them breaks the attribute line.
    KEY_MARKER_NAME = /\A(?:PK|FK|UK)(?![A-Za-z0-9_])/i

    # The attribute name. Column names Mermaid does not accept are turned
    # into a Mermaid-safe name ("full name" -> "full_name", "2fa" -> "_2fa",
    # "PK" -> "_PK"),
    # with a suffix ("_2", "_3", ...) when that name is taken by another
    # column of the model; notes keep the column name.
    def name(column)
      attribute_names.fetch(column.name)
    end

    # The human attribute name. human_attribute_name reads "." as a path
    # through associations ("x.y" -> the "y" of association "x"), so for a
    # column name containing "." the whole name is looked up instead, as
    # human_attribute_name would (the model and its ancestors, then
    # attributes.*), falling back to the humanized column name.
    def label(column)
      name = column.name
      return model.human_attribute_name(name) unless name.include?(".")

      scopes = model.lookup_ancestors.map { |klass| [model.i18n_scope, :attributes, klass.model_name.i18n_key] }
      scopes << [:attributes]
      scopes.each do |scope|
        translation = I18n.t(name, scope:, separator: UNSPLIT_SEPARATOR, default: nil)
        return translation if translation
      end

      name.humanize
    end

    # An I18n key separator that no column name contains, so that "x.y" is
    # looked up as one key.
    UNSPLIT_SEPARATOR = "\u0001"
    private_constant :UNSPLIT_SEPARATOR

    # Markers in Mermaid's order, e.g. ["PK", "FK"].
    def keys(column)
      name = column.name

      [
        ("PK" if primary_key_columns.include?(name)),
        ("FK" if foreign_key_columns.include?(name)),
        ("UK" if unique_columns.include?(name))
      ].compact
    end

    def notes(column)
      name = column.name

      [
        ("column: #{column.name}" if name(column) != column.name),
        ("nullable" if column.null),
        ("indexed" if indexed_columns.include?(name))
      ].compact
    end

    private

    def mermaid_name?(name)
      name.match?(MERMAID_NAME) && !name.match?(KEY_MARKER_NAME)
    end

    def attribute_names
      @attribute_names ||= begin
        names = columns.map(&:name)
        taken = names.select { |column_name| mermaid_name?(column_name) }

        names.to_h do |column_name|
          next [column_name, column_name] if mermaid_name?(column_name)

          base = column_name.gsub(/[^\p{L}\p{M}\p{Nd}_]|[ªº]/, "_")
          base = "_#{base}" unless base.match?(/\A[\p{L}_]/) && !base.match?(KEY_MARKER_NAME)
          name = base
          suffix = 1
          name = "#{base}_#{suffix += 1}" while taken.include?(name)
          taken << name

          [column_name, name]
        end
      end
    end

    def primary_key_columns
      @primary_key_columns ||= Array(model.primary_key).map(&:to_s)
    end

    # Only belongs_to keeps its foreign key on this model's table; the
    # foreign key of has_many / has_one lives on the other table. With STI,
    # the belongs_to of every subclass sharing the table count too, since
    # the entity stands for the whole table.
    def foreign_key_columns
      @foreign_key_columns ||= table_classes
        .flat_map { |klass| klass.reflect_on_all_associations(:belongs_to) }
        .flat_map { |reflection| Array(reflection.foreign_key).map(&:to_s) }
        .uniq
    end

    def table_classes
      [model, *model.descendants.select { |klass| klass.name && klass.table_name == model.table_name }]
    end

    # A column is unique on its own only when a unique index covers exactly
    # that column. Each column of a multi-column unique index is not, nor is
    # the column of a partial index (e.g. WHERE deleted_at IS NULL), which
    # lets the rows it leaves out repeat a value. The one exception is a
    # condition that only leaves out the column's own NULLs: NULLs never
    # conflict in a unique index, so it is as unique as without it.
    def unique_columns
      @unique_columns ||= column_indexes
        .select { |index| index.unique && index.columns.size == 1 }
        .select { |index| index.where.nil? || own_not_null_condition?(index) }
        .map { |index| index.columns.first }
    end

    # e.g. "email IS NOT NULL", or (("email" IS NOT NULL)) as PostgreSQL
    # reports it.
    def own_not_null_condition?(index)
      column = Regexp.escape(index.columns.first)
      index.where.to_s.strip.match?(/\A\(*\s*(?:#{column}|"#{column}"|`#{column}`|\[#{column}\])\s+IS\s+NOT\s+NULL\s*\)*\z/i)
    end

    def indexed_columns
      @indexed_columns ||= column_indexes.flat_map(&:columns).uniq
    end

    # Expression indexes (e.g. lower(email) on PostgreSQL) report their
    # columns as a String, not an Array of column names; they are skipped.
    def column_indexes
      @column_indexes ||= model.connection.indexes(model.table_name).select { |index| index.columns.is_a?(Array) }
    end
  end
end
