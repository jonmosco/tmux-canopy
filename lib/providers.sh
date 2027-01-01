# shellcheck shell=bash
# Executables are registered by the user in global options, never by pane
# output. Only describe returns configuration. collect returns literal data.
provider_plan() {
    local id path meta title icon scope seconds watch extra i=0
    workers=() titles=() icons=() scopes=() intervals=() watches=()
    for id in "${drawer_ids[@]}"; do
        path='' title='' icon='' scope='' seconds=0 watch=''
        case $id in
            pane|git|preview) ;;
            *)
                if read_option "@sideboard_provider_$id"; then
                    path=$value
                elif [[ -x $PWD/drawers/$id && -f $PWD/drawers/$id ]] && ! read_option "@sideboard_drawer_module_$id"; then
                    path=$PWD/drawers/$id
                fi ;;
        esac
        if [[ -n $path ]]; then
            if [[ $path != /* || ! -f $path || ! -x $path || $path == *';' ]]; then
                echo "Sideboard: invalid provider path for $id" >&2
                return 1
            fi
            meta=$("$path" describe) || return 1
            IFS='|' read -r title icon scope seconds extra <<< "$meta"
            if [[ $meta == *$'\n'* ]]; then watch=${meta#*$'\n'}; fi
            if [[ ! $title =~ ^[a-zA-Z0-9_\ -]+$ || -n $extra || $icon == *['#,'\[\]]* ||
                  ! $scope =~ ^(server|session|pane)$ || $watch == *$'\n'* ]]; then
                echo "Sideboard: invalid provider metadata for $id" >&2
                return 1
            fi
        fi
        if [[ -n $path || $id == git || $id == preview ]]; then
            refresh_interval "$id" "$seconds"
            seconds=$value
        fi
        workers[i]=$path titles[i]=$title icons[i]=$icon scopes[i]=$scope
        intervals[i]=$seconds watches[i]=$watch
        ((++i))
    done
}

provider_rows() {
    local id=$1 idx=$2 n line
    local key="@sideboard_data_$id"
    title=${titles[idx]} icon=${icons[idx]}
    rows=()
    for ((n=1;n<=9;n++)); do
        line='#{q/h:'$key'_'$n'}'
        if [[ ${scopes[idx]} == pane ]]; then
            line='#{?#{==:#{pane_id},#{'$key'_owner}},'$line',}'
        fi
        rows+=("$line")
    done
}

# Retire only Sideboard-owned runtime options. Global registration options
# and custom format definitions belong to their authors.
provider_remove() {
    local id=$1 session n
    local -a args
    refresh_monitor "$id" 0
    tmux set -gqu "@sideboard_render_$id"
    if ! read_option "@sideboard_worker_$id"; then return 0; fi
    args=(set -gqu "@sideboard_worker_$id" ';' set -gqu "@sideboard_scope_$id")
    for ((n=1;n<=9;n++)); do args+=(';' set -gqu "@sideboard_data_${id}_$n"); done
    tmux "${args[@]}"
    while read -r session; do
        args=(set -qu -t "$session" "@sideboard_data_${id}_owner")
        for ((n=1;n<=9;n++)); do
            args+=(';' set -qu -t "$session" "@sideboard_data_${id}_$n"
                   ';' set -qu -t "$session" "@sideboard_target_${id}_$n")
        done
        tmux "${args[@]}"
    done < <(tmux list-sessions -F '#{session_id}')
}

provider_install() {
    local previous id i
    previous=$(tmux show -gqv @sideboard_providers)
    # Older installs tracked only Git and Preview.
    local -a old_ids
    read -ra old_ids <<< "${previous:-git preview}"
    for id in "${old_ids[@]}"; do
        [[ $id =~ ^[a-z][a-z0-9_]*$ ]] || continue
        if [[ $action == unload || " ${drawer_ids[*]:-} " != *" $id "* ]]; then
            provider_remove "$id"
        fi
    done
    if [[ $action == unload ]]; then tmux set -gqu @sideboard_providers; return; fi
    for ((i=0;i<${#drawer_ids[@]};i++)); do
        id=${drawer_ids[i]}
        if [[ -n ${workers[i]} ]]; then
            if [[ $(tmux show -gqv "@sideboard_worker_$id") != "${workers[i]}" ||
                  $(tmux show -gqv "@sideboard_scope_$id") != "${scopes[i]}" ]]; then
                provider_remove "$id"
            fi
            tmux set -g "@sideboard_worker_$id" "${workers[i]}" \; set -g "@sideboard_scope_$id" "${scopes[i]}"
        elif read_option "@sideboard_worker_$id"; then
            provider_remove "$id"
        fi
        write_template "@sideboard_render_$id" "${renders[i]}"
        refresh_monitor "$id" "${intervals[i]}" "${watches[i]}"
    done
    tmux set -g @sideboard_providers "${drawer_ids[*]}"
}

provider_collect() {
    local id=$1 session=$2 pane=$3 filter=${4:-} path scope output line target n=0 key expected='' current=''
    local -a flags cmd
    path=$(tmux show -gqv "@sideboard_worker_$id")
    [[ -n $path ]] || return 0
    scope=$(tmux show -gqv "@sideboard_scope_$id")
    flags=(-t "$session")
    if [[ $scope == server ]]; then flags=(-g); fi
    if ! output=$("$path" collect "$session" "$pane" 2>/dev/null); then output='Provider unavailable'; fi
    if [[ -n $filter ]]; then
        [[ " $(tmux display -p "$filter")" == *" $session:$pane:$drawer_height "* ]] || return 0
    fi
    [[ $path == "$(tmux show -gqv "@sideboard_worker_$id")" ]] || return 0
    key="@sideboard_data_$id"
    cmd=()
    if [[ $scope == pane ]]; then
        cmd=(set -t "$session" "${key}_owner" "$pane" ';')
        expected="$pane|" current="#{${key}_owner}|"
    fi
    while ((n<9)); do
        ((++n))
        IFS= read -r line || line=''
        target=''
        if [[ $scope != server && $line =~ ^(%[0-9]+)$'\t' ]]; then
            target=${BASH_REMATCH[1]}
            line=${line#*$'\t'}
        fi
        line=${line//[[:cntrl:]]/}
        line=${line:0:128}
        expected+="$line"$'\n' current+="#{${key}_$n}"$'\n'
        if [[ $line == *';' ]]; then line=${line%?}'\;'; fi
        cmd+=(set "${flags[@]}" "${key}_$n" "$line" ';')
        if [[ $scope != server ]]; then
            expected+="$target|" current+="#{@sideboard_target_${id}_$n}|"
            cmd+=(set -t "$session" "@sideboard_target_${id}_$n" "$target" ';')
        fi
    done <<< "${output:-No data}"
    [[ $(tmux display -p -t "$session:" "${current}.") != "${expected}." ]] || return 0
    unset 'cmd[${#cmd[@]}-1]'
    tmux "${cmd[@]}"
}

provider_jump() {
    local n=${1:-1} session=${2:-} mode target window ids
    [[ $n =~ ^[1-9]$ ]] || return 2
    if [[ -z $session ]]; then session=$(tmux display -p '#{session_id}'); fi
    [[ $session =~ ^\$[0-9]+$ ]] || return 2
    [[ $(tmux display -p -t "$session:" "$drawer_state") == on ]] || return 1
    ids=$(tmux show -gqv @sideboard_providers)
    mode=$(tmux display -p -t "$session:" '#{@sideboard_drawer_mode}')
    if [[ -z $mode || " $ids " != *" $mode "* ]]; then mode=${ids%% *}; fi
    [[ $mode =~ ^[a-z][a-z0-9_]*$ ]] || return 1
    if [[ $(tmux show -gqv "@sideboard_scope_$mode") == pane ]]; then
        [[ $(tmux show -qv -t "$session" "@sideboard_data_${mode}_owner") == "$(tmux display -p -t "$session:" '#{pane_id}')" ]] || return 1
    fi
    target=$(tmux show -qv -t "$session" "@sideboard_target_${mode}_$n")
    [[ $target =~ ^%[0-9]+$ ]] || { echo 'Sideboard: no pane for this row.' >&2; return 1; }
    # A menu can outlive a row or a pane. Never follow a replacement.
    [[ -z ${3:-} || ( $3 == "$target" && ${4:-} == "$mode" ) ]] || return 1
    window=$(tmux list-panes -s -t "$session:" -F '#{pane_id} #{window_id}' | awk -v p="$target" '$1==p {print $2;exit}')
    [[ $window =~ ^@[0-9]+$ ]] || return 1
    tmux select-window -t "$session:$window" \; select-pane -t "$session:$window.$target"
}
