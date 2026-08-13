#!/usr/bin/env fish

# set fish_trace 1

# set default audio track to one of the preferred languages if exists
# using mkvmerge and mkvpropedit
#
set cur_dir $argv[1]

set -q cur_dir || set cur_dir "."

echo "cur_dir= $cur_dir"

if not test -d $cur_dir
	echo "$cur_dir does not exist or not a directory" >&2 
	return 1
end

set preferred_langs "eng" "fra" "ukr"

# select a preferred lang from the existing tracks
# if preferred langs not found return an empty string
function get_pref_lang -a all_langs
	for plang in $preferred_langs
		if contains $plang $$all_langs
			echo $plang
			return
		end
	end
	echo ""
end


set mfiles (find $cur_dir -not -path '*/.*' -name '*.mkv')
set nfiles (count $mfiles)


# set fish_trace 1

set nprocessed 0
for f in $mfiles 
	echo "Processing $f"
	
	set lines (mkvmerge -J $f | jq '
		.tracks[] | select(.type=="audio") | {
			id: .id, 
			language: .properties.language, 
			default: .properties.default_track}'
	)


	echo $lines

	set id_list (echo $lines | jq -r '.id')
	set lang_list (echo $lines | jq -r '.language')
	set def_list (echo $lines | jq -r '.default')


	set ntracks (count $id_list)
	
	set nprocessed (math $nprocessed + 1)

	if test $ntracks -lt 2 
		echo "Nothing to do for $f"
		continue
	end

	
	echo "lang_list=$lang_list, n="(count $lang_list)
	set -l pref_lang (get_pref_lang lang_list)


	if test -z $pref_lang
		echo "Did not find any of preferred langs in $f"
		echo "found: $lang_list"
		echo "preferred: $preferred_langs"
		continue
	end


	for i in (seq 1 (count $id_list))
		set -l tlang $lang_list[$i]
		set -l tid $id_list[$i]
		set -l tdef $def_list[$i]

		printf "id=%s, lang=%s, default=%s\n" $tid $tlang $tdef
		set tdef_new 0
		if string  match -q $pref_lang"*" -- $tlang
			if string match -q true -- $tdef
				break
			else
				set tdef_new 1	
			end
		else
			set tdef_new 0
		end
		
		# edit file audio track props
		mkvpropedit $f --edit track:a$tid --set flag-default=$tdef_new

		printf "new: id=%s, lang=%s, default=%s\n" $tid $tlang $tdef_new

		# sanity checks
		if test "$pref_lang" = "$tlang"
			test "$tdef_new" = "1" || exit 1
		else
			test "$tdef_new" = "0" || exit 1
		end


	end

end # loop over files

echo "Processed $nprocessed of $nfiles files"




