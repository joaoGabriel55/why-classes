# frozen_string_literal: true

require_relative "why_classes/version"
require_relative "why_classes/parser"
require_relative "why_classes/source_file"
require_relative "why_classes/offense"
require_relative "why_classes/ast/node_helpers"
require_relative "why_classes/ast/class_shape"
require_relative "why_classes/registry"
require_relative "why_classes/rule"
require_relative "why_classes/configuration"
require_relative "why_classes/config_loader"
require_relative "why_classes/disable_comments"
require_relative "why_classes/correction"
require_relative "why_classes/correction_plan"
require_relative "why_classes/file_finder"

# Rules self-register with the Registry when required.
require_relative "why_classes/rules/data_bucket"
require_relative "why_classes/rules/stateless_singleton_methods"
require_relative "why_classes/rules/function_bucket"
require_relative "why_classes/rules/invalid_initial_state"
require_relative "why_classes/rules/inheritance_for_mixins"
require_relative "why_classes/rules/single_attribute_reader"

require_relative "why_classes/options"
require_relative "why_classes/runner"
require_relative "why_classes/cli"

# why-classes detects the over-use of classes in Ruby (per Dave Thomas's talk)
# and suggests/applies refactorings toward modules, composition, Struct and Data.
module WhyClasses
end
