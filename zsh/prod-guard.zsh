# Production context guard for interactive zsh.
#
# - The prompt shows the active kube context and AWS profile, in bold red when the
#   name matches PROD_PATTERN.
# - kubectl, helm and aws ask you to type the context/profile name before a
#   mutating command runs against a matching target.
#
# PROD_PATTERN is a case-insensitive regular expression. Set it (and anything else
# work-specific) in ~/.zshrc.local, which is not part of this repository.
# Bypass once with `command kubectl ...`, or for a shell with PROD_GUARD=off.
# This is a guard against mistakes, not a security boundary: scripts and
# non-interactive shells do not load it.

: ${PROD_PATTERN:='prod|prd|live'}

# Succeeds when $1 looks like production.
_prod_match() {
    setopt localoptions nocasematch
    [[ -n $1 && $1 =~ $PROD_PATTERN ]]
}

# Sets REPLY to the current kube context, read from the kubeconfig without
# starting kubectl on every prompt.
_prod_kube_context() {
    local file line
    REPLY=''
    for file in ${(s.:.)${KUBECONFIG:-$HOME/.kube/config}}; do
        [[ -r $file ]] || continue
        for line in ${(f)"$(<$file)"}; do
            # Top-level key only; the value may be quoted.
            if [[ $line =~ '^current-context:[[:space:]]*["'"'"']?([^"'"'"'[:space:]]+)' ]]; then
                REPLY=$match[1]
                return
            fi
        done
    done
}

_prod_prompt_segment() {
    local ctx profile=${AWS_PROFILE:-$AWS_DEFAULT_PROFILE}
    _prod_kube_context
    ctx=$REPLY
    _PROD_PROMPT=''
    if [[ -n $ctx ]]; then
        if _prod_match $ctx; then
            _PROD_PROMPT+="%B%F{red}k8s:${ctx//\%/%%}%f%b "
        else
            _PROD_PROMPT+="%F{cyan}k8s:${ctx//\%/%%}%f "
        fi
    fi
    if [[ -n $profile ]]; then
        if _prod_match $profile; then
            _PROD_PROMPT+="%B%F{red}aws:${profile//\%/%%}%f%b "
        else
            _PROD_PROMPT+="%F{yellow}aws:${profile//\%/%%}%f "
        fi
    fi
}
typeset -ga precmd_functions
precmd_functions+=(_prod_prompt_segment)

# Asks for the target name; succeeds only when it is typed back exactly.
_prod_confirm() {
    local tool=$1 target=$2 command_line=$3 answer
    print -u2 -P "%B%F{red}$tool is about to change PRODUCTION target '${target//\%/%%}':%f%b"
    print -u2 -r -- "  $command_line"
    if ! read -r "answer?Type '$target' to continue: " < /dev/tty 2> /dev/tty; then
        print -u2 'Cancelled.'
        return 1
    fi
    if [[ $answer != "$target" ]]; then
        print -u2 'Cancelled.'
        return 1
    fi
}

kubectl() {
    local arg ctx='' kubeconfig='' skip_next='' want='' words=()
    for arg in "$@"; do
        if [[ -n $want ]]; then
            [[ $want == context ]] && ctx=$arg
            [[ $want == kubeconfig ]] && kubeconfig=$arg
            want=''
            continue
        fi
        if [[ -n $skip_next ]]; then
            skip_next=''
            continue
        fi
        case $arg in
            --context=*) ctx=${arg#--context=} ;;
            --context) want=context ;;
            --kubeconfig=*) kubeconfig=${arg#--kubeconfig=} ;;
            --kubeconfig) want=kubeconfig ;;
            -n|--namespace|-l|--selector|-o|--output|-f|--filename|-c|--container|--cluster|--user|-k|--kustomize)
                skip_next=1 ;;
            -*) ;;
            *) words+=("$arg") ;;
        esac
    done

    local mutating=''
    case ${words[1]-} in
        apply|create|delete|edit|patch|replace|scale|autoscale|set|label|annotate|taint|drain|cordon|uncordon|expose|run|exec|cp|debug)
            mutating=1 ;;
        rollout)
            [[ ${words[2]-} == (restart|undo|pause|resume) ]] && mutating=1 ;;
    esac

    if [[ -n $mutating && $PROD_GUARD != off ]]; then
        if [[ -z $ctx ]]; then
            if [[ -n $kubeconfig ]]; then
                KUBECONFIG=$kubeconfig _prod_kube_context
            else
                _prod_kube_context
            fi
            ctx=$REPLY
        fi
        if _prod_match $ctx; then
            _prod_confirm kubectl "$ctx" "kubectl $*" || return 1
        fi
    fi
    command kubectl "$@"
}

helm() {
    local arg ctx='' skip_next='' want='' words=()
    for arg in "$@"; do
        if [[ -n $want ]]; then
            ctx=$arg
            want=''
            continue
        fi
        if [[ -n $skip_next ]]; then
            skip_next=''
            continue
        fi
        case $arg in
            --kube-context=*) ctx=${arg#--kube-context=} ;;
            --kube-context) want=1 ;;
            -n|--namespace|-f|--values|--version|--kubeconfig) skip_next=1 ;;
            -*) ;;
            *) words+=("$arg") ;;
        esac
    done

    if [[ ${words[1]-} == (install|upgrade|uninstall|delete|rollback) && $PROD_GUARD != off ]]; then
        if [[ -z $ctx ]]; then
            _prod_kube_context
            ctx=$REPLY
        fi
        if _prod_match $ctx; then
            _prod_confirm helm "$ctx" "helm $*" || return 1
        fi
    fi
    command helm "$@"
}

aws() {
    local arg profile=${AWS_PROFILE:-$AWS_DEFAULT_PROFILE} skip_next='' want='' words=()
    for arg in "$@"; do
        if [[ -n $want ]]; then
            profile=$arg
            want=''
            continue
        fi
        if [[ -n $skip_next ]]; then
            skip_next=''
            continue
        fi
        case $arg in
            --profile=*) profile=${arg#--profile=} ;;
            --profile) want=1 ;;
            --region|--output|--query|--endpoint-url|--color|--ca-bundle|--cli-read-timeout|--cli-connect-timeout)
                skip_next=1 ;;
            -*) ;;
            *) words+=("$arg") ;;
        esac
    done

    local mutating=''
    if [[ ${words[1]-} == (configure|sso|help) ]]; then
        mutating=''
    elif [[ ${words[1]-} == s3 ]]; then
        [[ ${words[2]-} == (cp|mv|rm|sync|mb|rb) ]] && mutating=1
    elif [[ ${words[2]-} == (create|delete|put|update|modify|terminate|stop|start|reboot|run|invoke|attach|detach|associate|disassociate|authorize|revoke|register|deregister|enable|disable|reset|restore|replace|remove|add|tag|untag|cancel|import|set|send|publish|purge|execute|batch-delete|batch-write)* ]]; then
        mutating=1
    fi

    if [[ -n $mutating && $PROD_GUARD != off ]] && _prod_match $profile; then
        _prod_confirm aws "$profile" "aws $*" || return 1
    fi
    command aws "$@"
}
