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

  $_wv_dir     = "${data_dir}/web-vault-${wv_version}"
  $_wv_tarball = "${data_dir}/bw_web_${wv_version}.tar.gz"
  $_wv_url     = "${wv_download_url}${wv_version}/bw_web_${wv_version}.tar.gz"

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
}
