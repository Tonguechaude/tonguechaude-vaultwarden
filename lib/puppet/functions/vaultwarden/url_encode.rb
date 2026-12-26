# frozen_string_literal: true

require 'erb'

# Meant for e.g. the userinfo (user/password) part of a DATABASE_URL. Unlike
# the removed stdlib uriescape, this also encodes reserved delimiters
# (@, :, /, ...), which is what a component needs.
#
# @summary Percent-encodes a string for safe use as a URI component.
Puppet::Functions.create_function(:'vaultwarden::url_encode') do
  # @param str The string to encode
  # @return [String] the percent-encoded string
  dispatch :encode do
    param 'String', :str
    return_type 'String'
  end

  def encode(str)
    ERB::Util.url_encode(str)
  end
end
