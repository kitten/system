let
  keys = [ "REPLACE_WITH_HOST_PQ_AGE_PUBLIC_KEY" ];
  userKeys = [ "REPLACE_WITH_USER_PQ_AGE_PUBLIC_KEY" ];
  agentKeys = [ "REPLACE_WITH_AGENT_PQ_AGE_PUBLIC_KEY" ];
in
{
  "modules/base/encrypt/phil-age-key.age".publicKeys = keys;
  "modules/base/encrypt/agent-age-key.age".publicKeys = keys;

  "modules/base/encrypt/nix-access-tokens.conf.age".publicKeys = keys;

  "modules/agent/encrypt/agent-ssh.age".publicKeys = agentKeys;
  "modules/agent/encrypt/agent.env.age".publicKeys = agentKeys;

  "modules/server/encrypt/tailscale.age".publicKeys = keys;
  "modules/server/encrypt/rclone.conf.age".publicKeys = keys;
  "modules/server/encrypt/tangled-knot-ssh.age".publicKeys = keys;
  "modules/server/encrypt/gitconfig.age".publicKeys = keys;
  "modules/server/encrypt/vaultwarden.age".publicKeys = keys;
  "modules/server/encrypt/rclone-backup.env.age".publicKeys = keys;

  "modules/router/encrypt/pppoe-options.age".publicKeys = keys;

  "home/development/encrypt/claude.env.age".publicKeys = userKeys ++ agentKeys;
  "home/development/encrypt/cursor.env.age".publicKeys = userKeys ++ agentKeys;
  "home/development/encrypt/grok.env.age".publicKeys = userKeys ++ agentKeys;
  "home/development/encrypt/gh.env.age".publicKeys = userKeys;
  "home/development/encrypt/git-publication.age".publicKeys = userKeys;

  "home/fonts/encrypt/DankMono-Regular.otf.age".publicKeys = userKeys;
  "home/fonts/encrypt/DankMono-Bold.otf.age".publicKeys = userKeys;
  "home/fonts/encrypt/DankMono-Italic.otf.age".publicKeys = userKeys;
  "home/fonts/encrypt/codicon.otf.age".publicKeys = userKeys;
  "home/fonts/encrypt/faicon.ttf.age".publicKeys = userKeys;

  "home/base/encrypt/147CBD801C5E0D0C27DD006653D3D96FF952F652.key.age".publicKeys = userKeys;
  "home/base/encrypt/DDA4674BEB2FBE8A1EFB6F542FA66EDC2BFD54F5.key.age".publicKeys = userKeys;
  "home/base/encrypt/F6BECEF8FA360886C588883F90AD03CBE7B6450A.key.age".publicKeys = userKeys;

  "modules/automation/certs/mqtt.key.age".publicKeys = keys;
  "modules/automation/certs/mqtt.crt.age".publicKeys = keys;

  "modules/games/palworld/encrypt/palworld-passwd.age".publicKeys = keys;
}
