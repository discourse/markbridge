# frozen_string_literal: true

module Markbridge
  module Renderers
    module Discourse
      module Tags
        # Renders {AST::Details} as the +[details="…"]…[/details]+ block of
        # the discourse-details plugin.
        #
        # Markdown form: the BBCode has blank lines around it, so
        # consecutive details blocks don't merge and inline content next
        # to the block starts a new paragraph. The content inside is
        # stripped, so the opening tag and the body stand on adjacent
        # lines.
        #
        # html_mode form: a raw +<details><summary>…</summary>…</details>+,
        # with the title HTML-escaped.
        #
        # With +bbcode: false+, for a site without the plugin, the title is
        # a paragraph in bold in front of the content. There is no HTML
        # form: Discourse core keeps a raw +<details>+ only since
        # discourse/discourse#46648, older versions strip it.
        class DetailsTag < Tag
          DEFAULT_TITLE = "Summary"
          private_constant :DEFAULT_TITLE

          # @param bbcode [Boolean] write the BBCode of the plugin
          def initialize(bbcode: true)
            @bbcode = bbcode
          end

          def render(element, interface)
            child_context = interface.with_parent(element)
            content = interface.render_children(element, context: child_context).strip

            # A details block with nothing to show renders to nothing —
            # an empty [details] shell would only add noise to the output.
            # It is still a block, so a blank line keeps the text in front
            # and after it apart, except in an HTML block, which a blank
            # line would end.
            return interface.html_mode? ? "" : "\n\n" if content.empty?

            return without_plugin(element, content, interface) unless @bbcode
            return render_html(element.title, content) if interface.html_mode?

            # Blank lines keep the content apart from the two tag lines:
            # a table right in front of the closing tag would take the
            # tag line as a row, and a `---` right after the opening tag
            # would make it a heading. Discourse finds the closing tag
            # line first and reads the lines between as blocks, so the
            # blank lines change nothing there.
            opener = element.title ? %([details="#{element.title}"]) : "[details]"
            "\n\n#{opener}\n\n#{content}\n\n[/details]\n\n"
          end

          # The plain form starts with the content when there is no title,
          # and ends with the content in any case, so a list at that edge
          # of the content is at the edge of the output (see
          # Tag#leading_list). The BBCode form has its own lines there.
          def leading_list(element, interface)
            return nil if @bbcode || !element.title.to_s.strip.empty?

            interface.leading_list(element, children: true)
          end

          def trailing_list(element, interface)
            return nil if @bbcode

            interface.trailing_list(element, children: true)
          end

          private

          def render_html(title, content)
            label = title ? HtmlEscaper.escape(title) : DEFAULT_TITLE
            "<details><summary>#{label}</summary>#{content}</details>"
          end

          # The title as a paragraph in bold, rendered like any paragraph,
          # then the content. In html_mode a div keeps the block apart from
          # the text around it, as the blank lines do in Markdown.
          def without_plugin(element, content, interface)
            title = element.title.to_s.strip
            heading = ""
            unless title.empty?
              paragraph = AST::Paragraph.new << (AST::Bold.new << AST::Text.new(title))
              heading = interface.render_node(paragraph)
            end
            return "<div>#{heading}#{content}</div>" if interface.html_mode?

            heading = "#{heading.strip}\n\n" unless heading.empty?
            "\n\n#{heading}#{content}\n\n"
          end
        end
      end
    end
  end
end
