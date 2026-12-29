# frozen_string_literal: true

require 'date'

module Ptimelog
  module Command
    # Generate a standalone completion script. Pressing Tab needs neither Ruby nor the timelog.
    class Completion < CmdParse::Command
      def initialize
        super('completion', takes_commands: false)
        short_desc('Print a shell completion script')
        argument_desc(SHELL: 'bash or zsh')
      end

      def execute(shell)
        case shell
        when 'bash' then puts candidates, bash
        when 'zsh' then puts candidates, zsh
        else raise CmdParse::InvalidArgumentError, 'expected bash or zsh'
        end
      end

      private

      def dates
        names = Date::DAYNAMES + Date::ABBR_DAYNAMES + Date::MONTHNAMES + Date::ABBR_MONTHNAMES
        %w[today yesterday all month] + names.compact.map(&:downcase).uniq
      end

      # Both shells pass only the words between the command name and the cursor.
      def candidates
        <<~SH
          _ptimelog_candidates() {
              case "$#:${1-}" in
                  0:|1:help) choices=(#{command_parser.main_command.commands.keys.sort.join(' ')}) ;;
                  1:completion) choices=(bash zsh) ;;
                  *:show|*:summarize|*:upload|*:confirm)
                      shift
                      while (( $# )); do
                          case "$1" in
                              -t|--tag) (( $# > 1 )) || return 1; shift ;;
                              -*) ;;
                              *) return 1 ;;
                          esac
                          shift
                      done
                      choices=(#{dates.join(' ')})
                      ;;
                  *) return 1 ;;
              esac
          }
        SH
      end

      def bash
        <<~BASH
          _ptimelog() {
              local -a choices
              COMPREPLY=()
              _ptimelog_candidates "${COMP_WORDS[@]:1:COMP_CWORD-1}" || return 0
              COMPREPLY=( $(compgen -W "${choices[*]}" -- "${COMP_WORDS[COMP_CWORD]}") )
          }
          complete -F _ptimelog ptimelog
        BASH
      end

      def zsh
        <<~ZSH
          _ptimelog() {
              local -a choices
              _ptimelog_candidates "${(@)words[2,CURRENT-1]}" || return 1
              compadd -- "${choices[@]}"
          }
          compdef _ptimelog ptimelog
        ZSH
      end
    end
  end
end
