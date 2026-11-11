# frozen_string_literal: true

class PagesController < ApplicationController
  def plain
    render(
      html: "<h1>Plain Page</h1>".html_safe,
      layout: "application"
    )
  end

  def without_worker
    render(
      html: "<!DOCTYPE html><html><head>#{helpers.javascript_include_tag(
        'application',
        type: 'module'
      )}</head><body><h1>Without Worker</h1></body></html>".html_safe,
      layout: false
    )
  end
end
