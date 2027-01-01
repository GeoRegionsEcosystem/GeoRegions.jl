"""
    on(
        point :: Point2{<:Real},
        geo   :: GeoRegion;
        throw :: Bool = false,
        sigdigits :: Int = 10
    ) -> tf :: Bool

Check if a geographical point `point` is on the boundary of a shape of a GeoRegion defined by `geo`.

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
function on(
    point :: Point2{<:Real},
    geo   :: GeoRegion;
    throw :: Bool = false,
    sigdigits :: Int = 10
)

    if throw
        @info "$(modulelog()) - Performing a check to determine if the coordinates $(point) are within the specified region boundaries."
        flush(stderr)
    end

    plon = point[1]
    plat = round(point[2],sigdigits=sigdigits)

    while plon > 360;  plon -= 360 end
    while plon < -180; plon += 360 end

    plon1 = round(plon,sigdigits=sigdigits)
    plon2 = round(plon-360,sigdigits=sigdigits)
    plon3 = round(plon+360,sigdigits=sigdigits)

    isin = (geo.S <= plat <= geo.N) && any((plon1,plon2,plon3)) do x
        (geo.W <= x <= geo.E) && touches(Point(x,plat),geo.geometry.polygon)
    end

    if !isin
        throw ? error("$(modulelog()) - The requested coordinates $(Point(plon,plat)) are not on the region perimeter.") : return false
    else
        if throw
            @info "$(modulelog()) - The requested coordinates $(Point(plon,plat)) are on the region perimeter."
            flush(stderr)
        end
        return true
    end


end

"""
    on(
        geo1 :: GeoRegion,
        geo2 :: GeoRegion;
        n    :: Int = 2,
        throw   :: Bool = false,
        verbose :: Bool = false,
        sigdigits :: Int = 10
    ) -> tf :: Bool

Check if the GeoRegions `geo1` and `geo2` have the same shape. The order of `geo1` and `geo2` does not matter.

Arguments
=========
- `geo1` : The first GeoRegion
- `geo2` : The second GeoRegion

Keyword Arguments
=================
- `n` : The number of segments to split each of the `GeoRegion`s into. Default is 2.
- `throw` : If `true`, then if `geo1` does not have the same shape as `geo2`, an error is thrown and the program stops running.
- `verbose` : If `true`, print logs to screen.
- `sigdigits` : Specifies number of significant digits (i.e., precision) of the point coordinates used for checking. Defaults to 10.

Returns
=======
- `tf` : A `true`/`false` boolean.
"""
function on(
    geo1 :: GeoRegion,
    geo2 :: GeoRegion;
    n    :: Int = 2,
    throw   :: Bool = false,
    verbose :: Bool = false,
    sigdigits :: Int = 10
)

    if verbose
        @info "$(modulelog()) - Performing a check to determine if the $(geo1.name) GeoRegion  \"$(geo1.ID)\" shares the same shape as GeoRegion  \"$(geo2.ID)\"."
        flush(stderr)
    end

    lon1,lat1 = coordinates(geo1,n=n)
    lon2,lat2 = coordinates(geo2,n=n)

    isin = all(p -> nearboundary(p,geo2,sigdigits), Point2.(lon1,lat1)) &&
           all(p -> nearboundary(p,geo1,sigdigits), Point2.(lon2,lat2))

    if isin

        if verbose; @info "$(modulelog()) - The GeoRegion $(geo1.name) GeoRegion  \"$(geo1.ID)\" indeed shares the same shape as GeoRegion \"$(geo2.ID)\"." end
        return true
        
    else

        if throw
            error("$(modulelog()) - The GeoRegion $(geo1.name) GeoRegion \"$(geo1.ID)\" does not share the same shape as GeoRegion  \"$(geo2.ID)\"")
        else
            if verbose
                @warn "$(modulelog()) - The GeoRegion $(geo1.name) GeoRegion \"$(geo1.ID)\" does not share the same shape as GeoRegion  \"$(geo2.ID)\""
                flush(stderr)
            end
            return false
        end

    end

end

# Is `point` on the boundary of `geo`, allowing for floating-point error?  Points along
# a slanted edge can rarely be represented exactly, so an exact test is not enough when
# comparing GeoRegions.  With the default `sigdigits = 10` the tolerance is 1e-7º.
function nearboundary(point,geo,sigdigits)

    tol = exp10(3-sigdigits)
    shape = geo.geometry.shape

    for shift in (-360,0,360), j in 1:(length(shape)-1)

        p = shape[j] + Point2(shift,0)
        e = shape[j+1] - shape[j]
        w = point - p
        L2 = e[1]^2 + e[2]^2
        t = L2 > 0 ? clamp((w[1]*e[1] + w[2]*e[2]) / L2, 0, 1) : zero(L2)
        hypot(w[1] - t*e[1], w[2] - t*e[2]) <= tol && return true

    end

    return false

end
