"""
    in(
        point :: Point2{<:Real},
        geo   :: GeoRegion;
        throw :: Bool = false,
        sigdigits :: Int = 10
    ) -> tf :: Bool

Check if a geographical point `point` is within a GeoRegion defined by `geo`.

Arguments
=========
- `point` : A geographical point of Type `Point`.  Pass `Point(plon,plat)`, where `plon` and `plat` are the longitude and latitudes of the point.
- `geo`   : The GeoRegion struct container.

Keyword Arguments
=================
- `throw` : If `true`, then if `point` is not within `geo`, an error is thrown and the program stops running.
- `sigdigits` : Specifies number of significant digits (i.e., precision) of the point coordinates used for checking. Defaults to 10.

Returns
=======
- `tf` : A `true`/`false` boolean.
"""
function Base.in(
    point :: Point2{<:Real},
    geo   :: GeoRegion;
    throw :: Bool = false,
    sigdigits :: Int = 10
)

    if throw
        @info "$(modulelog()) - Performing a check to determine if the coordinates $(point) are within the specified region boundaries."
        flush(stderr)
    end
    
    plon = point[1]; plat = round(point[2],sigdigits=sigdigits)

    while plon > 360;  plon -= 360 end
    while plon < -180; plon += 360 end

    plon1 = round(plon,sigdigits=sigdigits)
    plon2 = round(plon-360,sigdigits=sigdigits)
    plon3 = round(plon+360,sigdigits=sigdigits)

    isin = (geo.S <= plat <= geo.N) && any((plon1,plon2,plon3)) do x
        (geo.W <= x <= geo.E) && coveredby(Point(x,plat),geo.geometry.polygon)
    end

    if !isin
        throw ? error("$(modulelog()) - The requested coordinates $(Point(plon,plat)) are not within the specified region boundaries.") : return false
    else
        if throw
            @info "$(modulelog()) - The requested coordinates $(Point(plon,plat)) are within the specified region boundaries."
            flush(stderr)
        end
        return true
    end


end

"""
    in(
        cgeo :: GeoRegion,
        geo  :: GeoRegion;
        n    :: Int = 100,
        throw   :: Bool = false,
        verbose :: Bool = false,
        sigdigits :: Int = 10
    ) -> tf :: Bool

Check if a child GeoRegion defined by `cgeo` is within another GeoRegion `geo`.

Arguments
=========
- `cgeo` : A GeoRegion that we postulate to be a "child", or a subset of the GeoRegion defined by `geo`.
- `geo` : A GeoRegion that we postulate to be a "parent", or containing the GeoRegion defined by `cgeo`.

Keyword Arguments
=================
- `n` : No longer used, as the check does not sample points along the edges. Kept so that existing code still works.
- `throw`  : If `true`, then if `cgeo` is not within `geo`, an error is thrown and the program stops running.
- `verbose` : If `true`, print logs to screen.
- `sigdigits` : Specifies number of significant digits (i.e., precision) of the point coordinates used for checking. Defaults to 10.

Returns
=======
- `tf` : A `true`/`false` boolean.
"""
function Base.in(
    cgeo :: GeoRegion,
    geo  :: GeoRegion;
    n    :: Int = 100,
    throw   :: Bool = false,
    verbose :: Bool = false,
    sigdigits :: Int = 10
)

    if verbose
        @info "$(modulelog()) - Performing a check to determine if the $(cgeo.name) GeoRegion ($(cgeo.ID)) is inside the $(geo.name) GeoRegion ($(geo.ID))"
        flush(stderr)
    end

    # let GeometryOps check the polygons, trying the child in each longitude frame.
    # This cannot see across the seam of a parent that spans all longitudes, so such
    # parents go straight to the edge check below
    isin = (geo.E - geo.W) < 360 && any((0,-360,360)) do shift
        coveredby(shiftpolygon(cgeo,shift),geo.geometry.polygon)
    end

    # coveredby() also has no tolerance for floating-point error, so before answering
    # "no" we check each edge, allowing for both
    if !isin
        cshape = cgeo.geometry.shape
        isin = all(1:(length(cshape)-1)) do i
            edgein(cshape[i],cshape[i+1],geo,sigdigits)
        end
    end

    if isin

        if verbose
            @info "$(modulelog()) - The GeoRegion \"$(cgeo.ID)\" ($(cgeo.name)) is indeed a subset of the GeoRegion \"$(geo.ID)\" ($(geo.name))"
            flush(stderr)
        end
        return true
        
    else

        if throw
            error("$(modulelog()) - The GeoRegion \"$(cgeo.ID)\" ($(cgeo.name)) is not a subset of the GeoRegion \"$(geo.ID)\" ($(geo.name))")
        else
            if verbose
                @warn "$(modulelog()) - The GeoRegion \"$(cgeo.ID)\" ($(cgeo.name)) is not a subset of the GeoRegion \"$(geo.ID)\" ($(geo.name))"
                flush(stderr)
            end
            return false
        end

    end

end

# Is the straight edge from `a` to `b` entirely within `geo`?  An edge can only
# move between inside and outside where it meets the boundary of `geo`, so we split
# it at those places and test a single point in each piece.
function edgein(a,b,geo,sigdigits)

    shape = geo.geometry.shape
    d  = b - a
    L2 = d[1]^2 + d[2]^2
    ts = [0.0,1.0] # breakpoints, as fractions of the distance from a to b

    for shift in (-360,0,360), j in 1:(length(shape)-1)

        p = shape[j] + Point2(shift,0)
        e = shape[j+1] - shape[j]
        w = p - a

        den = d[1]*e[2] - d[2]*e[1]
        if den != 0 # the two edges cross
            t = (w[1]*e[2] - w[2]*e[1]) / den
            u = (w[1]*d[2] - w[2]*d[1]) / den
            (0 < t < 1 && 0 <= u <= 1) && push!(ts,t)
        end

        if L2 > 0 # a vertex of geo lies on our edge (this covers overlapping edges)
            t = (w[1]*d[1] + w[2]*d[2]) / L2
            (0 < t < 1 && abs(w[1]*d[2] - w[2]*d[1]) <= 1e-9*sqrt(L2)) && push!(ts,t)
        end

    end

    sort!(ts)
    inside(p) = in(p,geo,sigdigits=sigdigits) || nearboundary(p,geo,sigdigits)
    inside(a) || return false

    for k in 1:(length(ts)-1)
        ts[k+1] - ts[k] > 1e-9 || continue
        inside(a + d*((ts[k]+ts[k+1])/2)) || return false
    end

    return true

end

# The polygon of `geo`, moved in longitude by `shift` degrees
shiftpolygon(geo,shift) = Polygon([p + Point2(shift,0) for p in geo.geometry.shape])
