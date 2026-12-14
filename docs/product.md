# Product charter and core behavior contract

Machine-enforced contract summary. Behavioral invariants are verified in `core/core_test.mbt`, `element/`, `scene/`, and `capability/`.

### App lifecycle
`New -> Running -> Stopping -> Stopped`.

### Entity identity and lifetime
`Live -> Destroying -> Dead`.
