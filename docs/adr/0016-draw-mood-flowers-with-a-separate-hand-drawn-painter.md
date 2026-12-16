# Draw mood flowers with a separate hand-drawn painter

Status: accepted

Mood flowers are described as exact bloom parts (discs, ovals, rings and shapes) that the exact painter also uses for the opening arrow, garden seeds and meadow shapes. To make every flower look drawn by one hand, a separate hand-drawn painter turns the same parts into off-register washes and pressure-varying pen strokes from a fixed seed per flower, built once per kind and cached, and the meadow bakes them into its atlas as before; shading for rose, peony, poppy and daffodil is added as extra flat parts inside the existing outlines, so the part data stays the single source. A hand-drawn mode inside the exact painter was rejected because every non-flower shape would carry the switch, and exported image assets were rejected because they cannot be recoloured per plant in the meadow or scaled without blur.
