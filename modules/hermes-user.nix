{
  # For hosts other than catalyst, where the hermes-agent module defines this user.
  users.users.hermes = {
    isNormalUser = true;
    extraGroups = [
      "systemd-journal"
      "dialout"
    ];
    openssh.authorizedKeys.keys = [
      "restrict ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICMXio8G3QOGD7JVNtXC2L8My3TF8wpq7KIwdIhBsUUr hermes@catalyst"
    ];
  };
}
