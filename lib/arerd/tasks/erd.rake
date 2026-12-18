# frozen_string_literal: true

require "arerd/erd_generator"

namespace :db do
  namespace :erd do
    desc "Output the ER diagram of the ActiveRecord models as Mermaid to STDOUT"
    task mermaid: :environment do
      models, associations = Arerd::ErdGenerator.collect_models_and_associations.values_at(:models, :associations)
      puts Arerd::ErdGenerator.generate_mermaid(models:, associations:)
    end

    desc "Output the ER diagram of the ActiveRecord models as a Markdown Mermaid block to STDOUT"
    task markdown: :environment do
      models, associations = Arerd::ErdGenerator.collect_models_and_associations.values_at(:models, :associations)
      puts Arerd::ErdGenerator.generate_markdown(models:, associations:)
    end
  end
end
