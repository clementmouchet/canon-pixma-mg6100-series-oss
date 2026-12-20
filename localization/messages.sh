# Shared by the command-line tools and Installer's postinstall script.
# Select the language before invoking any tools that need LC_ALL=C.
mg_locale=${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}
if [ -z "$mg_locale" ]; then
    mg_locale=$(/usr/bin/defaults read -g AppleLanguages 2>/dev/null |
        /usr/bin/awk '/[a-zA-Z]/ { gsub(/[ ",]/, ""); print; exit }') || mg_locale=en
fi
mg_language=$(printf '%s' "${mg_locale%%[-_.@]*}" | LC_ALL=C /usr/bin/tr '[:upper:]' '[:lower:]')
case $mg_language in
    [a-z][a-z]) ;;
    *) mg_language=en ;;
esac

mg_message() {
    local key=$1 format
    shift
    if ! format=$(/usr/bin/plutil -extract "$key" raw -o - "$mg_locale_dir/$mg_language.strings" 2>/dev/null); then
        format=$(/usr/bin/plutil -extract "$key" raw -o - "$mg_locale_dir/en.strings") || return 1
    fi
    printf -- "$format\n" "$@"
}
