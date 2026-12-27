# Chamberlain's Room Ambience

Ambience and music for each room of your house. A blacksmith's hammer in the
workshop, waves in the bedroom, a crowd in the great hall. Your group or your
guild hears the same sounds when they visit, and a change you make reaches
them right away.

The game already knows which room you stand in, so you only pick the sounds.

## How to use it

Stand in a room of your own house and click the pencil on the strip, or type
`/roomambience`. Ambience is on the left, where you click a common sound or
search the game's whole list. Up to 3 of them play together. The right side
holds up to 12 music tracks that play in turn, or shuffled. The Whole house page
picks what plays in every room you haven't set. Out on your plot the yard works
the same way as a room.

The strip at the bottom of the screen shows what's playing. Left click the
speaker to mute the house you're in. Right click it for a menu that mutes
every house, opens the settings or blocks a house.

Custom in the sounds window plays your own mp3 and ogg files over the public
sounds. Only you hear them and they're never sent. `MusicTools/Tutorial.html`
shows how to add songs.

Sharing is off until you turn it on with Share with my group or Share with my
guild in the settings. Sounds go out when somebody walks into a house or joins
your group, and when the owner changes a room. Nobody sees a popup or a chat
line. A visitor hears your rooms only with this addon installed and the same
switch turned on.

If you also use Chamberlain, which plays room sounds too, this addon stays
quiet so the two don't play over each other. Rooms you set here still reach
your group.

## Slash commands

`/ramb` is the short form of all of these.

- `/roomambience` opens the sounds window
- `/roomambience settings` opens the settings
- `/roomambience strip` shows or hides the strip
- `/roomambience mute` mutes or unmutes every house
- `/roomambience version` prints the version

The minimap button does the two you'll want most: left click shows or hides
the strip, right click opens the sounds window.

## Development

`make lint` and `make check` run luacheck and the stylua check. The music and
ambience lists come from the wowdev community listfile:

```
python make_lists.py path/to/community-listfile.csv
```

Run it again after a patch so new zones show up in the pickers.
