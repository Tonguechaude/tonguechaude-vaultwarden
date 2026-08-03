# @summary Installs the vaultwarden web-vault frontend (prebuilt from bw_web_builds).
#
# @api private
#
class vaultwarden::web_vault {
  assert_private()

  $vw_user         = $vaultwarden::vw_user
  $vw_group        = $vaultwarden::vw_group
  $data_dir        = $vaultwarden::data_dir
  $wv_download_url = $vaultwarden::wv_download_url
  $wv_version      = $vaultwarden::wv_version
  $wv_ensure       = $vaultwarden::wv_ensure

  $_wv_dir          = "${data_dir}/web-vault"
  $_wv_version_file = "${_wv_dir}/.puppet_wv_version"
  $_wv_tarball      = "${data_dir}/bw_web_${wv_version}.tar.gz"
  $_wv_url          = "${wv_download_url}${wv_version}/bw_web_${wv_version}.tar.gz"

  # Unlike the vaultwarden binary's GitHub source archive, the bw_web_builds
  # release tarball always extracts into a fixed "web-vault" directory,
  # regardless of tag, so a version bump can't be tracked via the extraction
  # path itself. A marker file records the currently extracted version, and
  # the directory is wiped before re-extracting whenever it doesn't match.
  exec { 'remove stale web-vault':
    command => "rm -rf ${_wv_dir}",
    path    => ['/usr/bin', '/bin'],
    onlyif  => "/usr/bin/test \"$(cat ${_wv_version_file} 2>/dev/null)\" != \"${wv_version}\"",
    before  => Archive[$_wv_tarball],
  }

  archive { $_wv_tarball:
    ensure          => $wv_ensure,
    source          => $_wv_url,
    extract         => true,
    extract_path    => $data_dir,
    creates         => $_wv_dir,
    cleanup         => true,
    checksum_verify => false,
    require         => File[$data_dir],
  }

  file { $_wv_dir:
    ensure  => stdlib::ensure($wv_ensure, 'directory'),
    owner   => $vw_user,
    group   => $vw_group,
    mode    => '0755',
    require => Archive[$_wv_tarball],
  }

  file { $_wv_version_file:
    ensure  => stdlib::ensure($wv_ensure, 'file'),
    content => $wv_version,
    owner   => $vw_user,
    group   => $vw_group,
    require => File[$_wv_dir],
    notify  => Class['vaultwarden::service'],
  }
}
