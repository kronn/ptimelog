# frozen_string_literal: true

$LOAD_PATH.unshift File.dirname(__FILE__)

# Autoloading and such
module Ptimelog
  autoload :Configuration, 'ptimelog/configuration'
  autoload :DataSource, 'ptimelog/data_source'
  autoload :DeprecationWarning, 'ptimelog/deprecation_warning'
  autoload :Entry, 'ptimelog/entry'
  autoload :Error, 'ptimelog/error'
  autoload :Joiner, 'ptimelog/joiner'
  autoload :NamedDate, 'ptimelog/named_date'
  autoload :NullPathname, 'ptimelog/null_pathname'
  autoload :Script, 'ptimelog/script'
  autoload :VERSION, 'ptimelog/version'

  # datasources

  # obsidian
  autoload :Operon, 'ptimelog/operon'

  # timelog.txt
  autoload :Day, 'ptimelog/day'
  autoload :Timelog, 'ptimelog/timelog'
  autoload :MonthNotSupported, 'ptimelog/month_not_supported'

  # Collection of commands available at the CLI
  module Command
    autoload :Completion, 'ptimelog/command/completion'
    autoload :Confirm, 'ptimelog/command/confirm'
    autoload :Edit, 'ptimelog/command/edit'
    autoload :Info, 'ptimelog/command/info'
    autoload :Show, 'ptimelog/command/show'
    autoload :Summarize, 'ptimelog/command/summarize'
    autoload :Upload, 'ptimelog/command/upload'
  end
end
