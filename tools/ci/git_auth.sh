# Sourced by the workflow scripts. Gives git the job token through the
# environment, so it is never written to disk or shown in a command line.
auth="$(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')"
echo "::add-mask::$auth" >&2
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="http.$SERVER/.extraheader"
export GIT_CONFIG_VALUE_0="AUTHORIZATION: basic $auth"
unset auth
remote="$SERVER/$REPOSITORY.git"
