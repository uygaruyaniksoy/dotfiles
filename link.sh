# scripts
rm -rf $HOME/.scripts
ln -s $PWD/scripts $HOME/.scripts

rm -rf $HOME/.profile
ln -s $PWD/profile $HOME/.profile
source $HOME/.profile

# config
CONFIGS=( i3 sxhkd polybar kitty zsh picom kmonad karabiner tmux )
for c in "${CONFIGS[@]}"
do
	echo "Link $c? (y/n)"
	read RESPONSE
	if [ $RESPONSE = 'y' ]; then
		rm -rf $CONFIG/$c
		ln -s $PWD/$c $CONFIG/$c
	fi
done

# herdr: only config.toml + helper scripts are dotfiles-managed. The rest of
# $CONFIG/herdr (sockets, logs, session.json) is runtime state and must stay
# put — don't symlink the whole directory, or a running herdr instance loses
# its socket.
echo "Link herdr? (y/n)"
read RESPONSE
if [ $RESPONSE = 'y' ]; then
	mkdir -p $CONFIG/herdr
	for f in config.toml claude-herdr-title.sh new-workspace-claude.sh gather-agents.sh new-agent-space.sh
	do
		rm -f $CONFIG/herdr/$f
		ln -s $PWD/herdr/$f $CONFIG/herdr/$f
	done
fi
