# frozen_string_literal: true

# @summary Quotes a value for safe use in a systemd EnvironmentFile.
#   systemd treats backslash as an escape character and strips unquoted
#   leading/trailing whitespace, so raw secrets containing '\' or '"' would
#   be silently mangled before the service sees them. Wrapping the value in
#   double quotes with '\' and '"' escaped makes systemd hand it over verbatim.
Puppet::Functions.create_function(:'vaultwarden::env_escape') do
  # @param str The value to quote
  # @return [String] the double-quoted, escaped value
  dispatch :escape do
    param 'String', :str
    return_type 'String'
  end

  def escape(str)
    %("#{str.gsub(%r{(["\\])}, '\\\\\1')}")
  end
end
