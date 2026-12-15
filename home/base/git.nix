{ lib, config, pkgs, user, ... }:

with lib;
let
  cfg = config.modules.git;
  claude = config.modules.development.claude;
  home = config.home.homeDirectory;

  excludesFile = pkgs.writeTextFile {
    name = ".gitignore";
    text = ''
      # macOS: General
      .DS_Store
      .AppleDouble
      .LSOverride
      ._*

      # macOS: Files that might appear in the root of a volume
      .DocumentRevisions-V100
      .fseventsd
      .Spotlight-V100
      .TemporaryItems
      .Trashes
      .VolumeIcon.icns
      .com.apple.timemachine.donotpresent

      # Xcode
      xcuserdata/

      # Linux: hidden files
      *~
      .fuse_hidden*
      .directory
      .Trash-*
      .nfs*

      # direnv + nix devshell artifacts (no-op when already tracked)
      .envrc
      .envrc.local
      /.direnv/
      /.devshell/

      # Local scratch space
      /.scratch/
    '' +
      (optionalString claude.enable ''
        .claude/
      '');
  };

  localhostNoPromisor = pkgs.writeText "git-localhost-no-promisor" (generators.toGitINI {
    "remote \"origin\"" = {
      promisor = false;
      partialclonefilter = "";
    };
  });

  userType = types.submodule {
    options = {
      name = mkOption {
        type = types.str;
        example = "Sample Name";
      };
      email = mkOption {
        type = types.str;
        example = "sample@name.com";
      };
    };
  };
in {
  imports = [ ./git-porter.nix ];

  options.modules.git = {
    enable = mkOption {
      default = true;
      description = "Git Configuration";
      type = types.bool;
    };

    user = mkOption {
      default = {
        name = "Phil Pluckthun";
        email = "phil@kitten.sh";
      };
      description = "Git user information";
      type = userType;
    };

    directory = mkOption {
      type = types.strMatching "/[^\n]+";
      default = "${home}/git";
      defaultText = literalExpression "\"\${config.home.homeDirectory}/git\"";
      description = "Absolute directory for GitHub clones and shared agent instructions, within the home directory.";
    };

    signingKey = mkOption {
      description = "Git Signing key";
      type = types.nullOr types.str;
    };
  };

  config = mkIf cfg.enable {
    home.packages = with pkgs; [ git-crypt ];

    home.activation.gitDirectory = hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
      run mkdir -p -m 0700 -- ${escapeShellArg cfg.directory}
      run chmod 0700 -- ${escapeShellArg cfg.directory}
    '';

    programs.git = {
      enable = true;

      signing = mkIf (cfg.signingKey != null) {
        signByDefault = true;
        key = cfg.signingKey;
      };

      ignores = [
        ".DS_Store"
        "*.sw[nop]"
        "*.undodir"
        ".env"
        "*.orig"
      ];

      lfs = {
        enable = true;
      };

      settings = let
        getAlias = removeSuffix "\n" ''
          !f() {
            if [ "$#" -ne 1 ]; then
              echo "Usage: git get <org>/<repo>" >&2
              return 2
            fi
            owner=''${1%%/*}
            repo=''${1#*/}
            case "$owner" in
              ""|*[!a-zA-Z0-9-]*) echo "Invalid GitHub owner: $owner" >&2; return 2 ;;
            esac
            case "$repo" in
              ""|.|..|*[!a-zA-Z0-9._-]*) echo "Invalid GitHub repository: $repo" >&2; return 2 ;;
            esac
            [ "$owner/$repo" = "$1" ] || { echo "Expected <org>/<repo>" >&2; return 2; }
            directory=${escapeShellArg cfg.directory}/"$1"
            if [ -e "$directory" ] || [ -L "$directory" ]; then
              if [ ! -d "$directory" ] || [ "$(git -C "$directory" rev-parse --show-toplevel 2>/dev/null)" != "$(cd "$directory" && pwd -P)" ]; then
                echo "Not a checkout: $directory" >&2
                return 1
              fi
              expected=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
              matched=false
              for remote in $(git -C "$directory" remote); do
                url=$(git -C "$directory" remote get-url "$remote") || return
                case "$url" in
                  git@github.com:*) url=''${url#git@github.com:} ;;
                  ssh://git@github.com/*) url=''${url#ssh://git@github.com/} ;;
                  https://github.com/*) url=''${url#https://github.com/} ;;
                  *) continue ;;
                esac
                url=''${url%.git}
                [ "$(printf '%s' "$url" | tr '[:upper:]' '[:lower:]')" = "$expected" ] && matched=true
              done
              if [ "$matched" != true ]; then
                echo "No remote matches $1 in $directory" >&2
                return 1
              fi
            else
              git clone "git@github.com:$1.git" "$directory" --no-single-branch --shallow-since="1 year ago" || return
            fi
            printf '%s\n' "$directory"
          }; f
        '';
        prAlias = removeSuffix "\n" ''
          !f() {
            if [ "$#" -ne 1 ]; then
              echo "Usage: git pr <number>" >&2
              return 2
            fi
            case "$1" in
              ""|*[!0-9]*) echo "Expected a PR number" >&2; return 2 ;;
            esac
            remote=origin
            if git remote get-url upstream >/dev/null 2>&1; then remote=upstream; fi
            ref="refs/pull/$remote/$1"
            git fetch "$remote" "+refs/pull/$1/head:$ref" && git switch --detach "$ref"
          }; f
        '';

        remoteConfig = {
          partialclonefilter = "blob:none";
          tagOpt = "--no-tags";
          promisor = true;
        };
      in {
        user = cfg.user;

        alias = {
          s = "status -s";
          last = "log -1";
          lol = "log --pretty=longline --decorate --date=relative";
          lrel = "log --pretty=longline --pretty=longline --graph --decorate --date=relative --boundary remotes/origin/HEAD...HEAD";
          lloc = "log --pretty=longline --graph --decorate --date=relative --boundary ^remotes/origin/HEAD HEAD";
          recommit = "commit -a --amend --no-edit";
          pushf = "push --force-with-lease";
          glog = "log --pretty=longline --decorate --all --graph --date=relative";
          base = "!f() { git cherry remotes/origin/HEAD HEAD | awk '/^\\+/ {print $2;exit}'; }; f";
          journal = "!f() { git commit -a -m \"$(date +'%Y-%m-%d %H:%M:%S')\"; }; f";
          get = getAlias;
          pr = prAlias;
          normalize-remotes = "!f() { for r in $(git remote); do git config remote.\"$r\".partialclonefilter blob:none && git config remote.\"$r\".promisor true && echo \"normalized $r\"; done; }; f";
        };

        commit.gpgSign = true;
        tag.gpgSign = true;
        push.gpgSign = "if-asked";

        column.ui = "auto";
        color.ui = "auto";
        init.defaultBranch = "main";
        help.autocorrect = "prompt";

        branch.sort = "-committerdate";
        tag.sort = "-version:refname";
        commit.verbose = true;

        status = {
          showUntrackedFiles = "all";
          submoduleSummary = true;
        };

        diff = {
          tool = "vimdiff";
          submodule = "log";
          algorithm = "histogram";
          colorMoved = "plain";
          colorMovedWS = "allow-indentation-change";
          mnemonicPrefix = true;
          compactionHeuristic = true;
          rename = true;
        };

        push = {
          default = "simple";
          recurseSubmodules = "on-demand";
          autoSetupRemote = true;
          atomic = true;
        };

        rebase = {
          autoSquash = true;
          autoStash = true;
          updateRefs = true;
          missingCommitsCheck = "error";
        };

        merge = {
          ff = "only";
          tool = "vimdiff";
          keepbackup = false;
        };

        fetch = {
          prune = true;
          all = true;
          recurseSubmodules = "on-demand";
        };

        rerere = {
          enabled = true;
          autoupdate = true;
        };

        core = {
          autocrlf = false;
          excludesfile = toString excludesFile;
          fsmonitor = true;
          untrackedCache = true;
        };

        pull.rebase = true;
        difftool.prompt = false;
        mergetool.prompt = true;
        transfer.fsckobjects = true;
        fetch.fsckobjects = true;
        submodule.recurse = true;

        receive = {
          denyNonFastForwards = false;
          shallowUpdate = true;
          fsckObjects = true;
          autogc = true;
        };

        "mergetool \"vimdiff\"".cmd = "nvim -d $LOCAL $REMOTE $MERGED -c '$wincmd w' -c 'wincmd J'";
        pretty.longline = "tformat:%C(yellow)%h %Cred%D %Creset%<(50,mtrunc)%s %Cblue(%cd, %al)";

        "remote \"origin\"" = remoteConfig;
      };

      includes = map (pattern: {
        condition = "hasconfig:remote.*.url:${pattern}";
        path = localhostNoPromisor;
      }) [
        "${user}@localhost:*/**"
        "localhost:*/**"
        "ssh://${user}@localhost/**"
      ];
    };
  };
}
