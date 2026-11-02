# frozen_string_literal: true

module Ptimelog
  # A month resolves to a range, which NamedDate would turn into :all further down
  class MonthNotSupported < Ptimelog::Error
    def initialize(day)
      super(<<~MSG)
        The timelog-datasource cannot show a whole month (#{day}).

          Please request a single day, e.g. 'ptimelog show #{day.first}'
        or just everything with 'ptimelog show all'
      MSG
    end
  end
end
