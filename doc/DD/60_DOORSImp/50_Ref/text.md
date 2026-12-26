# References

References in DOORS can be used to include individual objects of any DOORS module and its objects beneath (e.g. a chapter).

The objects reference is defined by the key word '`REF `' followed by a qualified DocDir link added to a new DOORS object as follows:
```
REF docdir:///urn:<urn>/<ref_type>[?view=<view>]
```

By using the reference type `subfragments` all DOORS objects beneath the linked object (higher DOORS object level) are concerned, otherwise by using the reference type `fragment` the linked object itself including all objects underneath are concerned.

The optional view query parameter can specify a filtered view, that is applied when resolving the reference.

The objects reference within a DOORS module may not refer to a complete DOORS module.

The DOORS importer replaces objects references by an internal DocDir reference.
The DocDir reference will be dereferenced during the [deploy process](dd:urn:uuid:6fee46b4-34df-47b4-a99e-131280567647).

See also the description of [references][REF].

[REF]: dd:urn:uuid:844d96f1-3020-4361-9f05-0dc9f718ccec
