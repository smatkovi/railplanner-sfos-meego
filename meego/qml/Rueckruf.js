// Callbacks are kept here and never in a "property variant": QML 1 (Qt 4.7)
// does not store a function assigned to a variant property, it CALLS it on
// the spot (checked on the N9). A confirmation dialog built that way runs
// its action as soon as it opens. Not a .pragma library, so every component
// that imports this file gets its own copy.
var ja = null
var nein = null
