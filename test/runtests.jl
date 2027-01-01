using Dates
using GeoRegions
using Logging
using Test

@testset "Test Creation, Detection and Removal of GeoRegions" begin

    geo = GeoRegion(
        [0,360,360,0,0], [-30,-30,30,30,-30],
        ID = "TRP", pID = "GLB", name = "Tropics",
    )
    @test !isgeo(geo,throw=false)
    @test add(geo) === nothing
    @test isgeo(geo,throw=false)
    rm(geo)
    @test !isID("TRP",throw=false)

    geo1 = GeoRegion(
        [0,360,360,0,0], [-30,-30,30,30,-30],
        ID = "TRP", pID = "GLB", name = "Tropics", save = true
    )
    geo2 = GeoRegion(
        [0,360,360,0,0], [-10,-10,10,10,-10],
        ID = "TRP_DTP", pID = "GLB", name = "Deep Tropics", save = true
    )
    @test  isID("TRP",throw=false)
    @test  isgeo(geo1,throw=false)
    @test  rm(geo1) === nothing
    @test !isgeo(geo1,throw=false)
    @test  isgeo(geo2,throw=false)
    @test  rmID("TRP_DTP") === nothing
    @test !isgeo(geo2,throw=false)

end

@testset "Testing Directory Specification for Custom GeoRegions" begin

    @test !isID("TRP",path=pwd(),throw=false)
    geo1 = GeoRegion(
        [0,360,360,0,0], [-30,-30,30,30,-30],
        ID = "TRP", pID = "GLB", name = "Tropics",
        path = pwd(), save = true
    )
    @test !isID("TRP",throw=false)
    @test  isID("TRP",path=pwd(),throw=false)
    @test  isgeo(geo1,throw=false)
    @test !isgeo(geo1,path=homedir(),throw=false)
    @test_throws "not a valid GeoRegion identifier" rm(geo1,path=homedir())
    @test  rm(geo1) === nothing
    @test !isgeo(geo1,throw=false)

end

@testset "Test that all predefined GeoRegions work" begin

    IDvec,_ = GeoRegions.listall()
    for ID in IDvec
        @test isID(ID,throw=false);
        @test isgeo(GeoRegion(ID),throw=false);
    end

end

rect(W,E,S,N;kw...) = GeoRegion([W,E,E,W],[S,S,N,N];kw...)

@testset "Test in() for points and GeoRegions" begin

    geo = rect(0,40,0,40)
    @test  Point2(20,20)   in geo
    @test  Point2(0,20)    in geo    # on the boundary
    @test  Point2(380,20)  in geo    # longitude shifted by 360º
    @test  Point2(-340,20) in geo
    @test !(Point2(50,20)  in geo)
    @test !(Point2(20,50)  in geo)
    @test_throws("not within", in(Point2(50,20),geo,throw=true))

    @test  rect(5,10,5,10)    in geo
    @test  rect(0,40,0,40)    in geo
    @test  rect(365,370,5,10) in geo
    @test !(rect(30,50,5,10)  in geo)
    @test !(rect(50,60,5,10)  in geo)
    @test_throws("not a subset", in(rect(50,60,5,10),geo,throw=true))

    # concave parent: the child spans the notch of a U shape
    ugeo = GeoRegion([0,40,40,30,30,10,10,0],[0,0,40,40,10,10,40,40])
    @test !(rect(5,35,20,30) in ugeo)

    # a slot only 0.01º wide, which sampling points along the edges would miss
    slot = GeoRegion([0,40,40,20.11,20.11,20.1,20.1,0],[0,0,40,40,10,10,40,40])
    @test !(rect(5.005,35,20,30) in slot)
    @test   slot in slot

    # children that straddle the longitude edge of the parent
    @test  GeoRegion("AR6_NEU") in GeoRegion("GLB")
    @test  rect(-10,40,-10,10)  in rect(0,360,-30,30)
    @test !(rect(-10,40,-10,40) in rect(0,360,-30,30))

    # both span all longitudes, with latitudes that vary and different starting longitudes
    wavy = GeoRegion([0,90,180,270,360,360,270,180,90,0],[-30,-20,-40,-25,-30,30,25,40,20,30])
    @test  wavy in wavy
    @test  rect(-180,180,-15,15) in wavy
    @test !(rect(-180,180,-22,22) in wavy)
    @test  rect(350,355,0,5)    in rect(-20,20,-10,10)

end

@testset "Test on() for points and GeoRegions" begin

    geo = rect(0,40,0,40)
    @test  on(Point2(0,20),geo)
    @test  on(Point2(360,20),geo)
    @test !on(Point2(20,20),geo)
    @test !on(Point2(50,20),geo)
    @test_throws "not on" on(Point2(20,20),geo,throw=true)

    # same shape: different start vertex, extra collinear vertex, shifted by 360º
    @test  on(geo,GeoRegion([40,40,0,0],[0,40,40,0]))
    @test  on(geo,GeoRegion([0,20,40,40,0],[0,0,0,40,40]))
    @test  on(geo,rect(360,400,0,40))
    @test !on(geo,rect(0,30,0,40))
    @test_throws "does not share the same shape" on(geo,rect(0,30,0,40),throw=true)

end

@testset "Test coordinates that are not round numbers" begin

    box = rect(1/3,10/3,1/3,10/3)
    tri = GeoRegion([0.1,10.7,5.3]./3,[0.2,3.1,9.7]./3)
    for geo in (box,tri)
        @test  geo in geo
        @test  on(geo,geo)
        @test  geo == geo
    end
    @test !on(box,rect(1/3,10/3,1/3,10/3+1e-3))
    @test !(rect(1/3,10/3+1e-3,1/3,10/3) in box)

    mktempdir() do path
        geo = GeoRegion([0.1,10.7,5.3]./3,[0.2,3.1,9.7]./3, ID="TRI", pID="GLB", name="Triangle", path=path, save=true)
        @test isgeo(geo,path=path)
        @test GeoRegions.isgeoshape(geo,path=path)
        GeoRegions.rm(geo,path=path)
        @test !isID("TRI",path=path,throw=false)
    end

end

@testset "Test loading, tables and shape detection" begin

    mktempdir() do path

        rect(10,31,1,17, ID="BOX", pID="GLB", name="Box", path=path, save=true)

        geovec = GeoRegions.loadGeoRegions(path=path,giorgi=true,srex=true,ar6=true,warn=false)
        IDs = [geo.ID for geo in geovec]
        @test "BOX" in IDs
        @test "AR6_NEU" in IDs
        @test sort(IDs) == sort(GeoRegions.listall(path)[1])

        table = mktemp() do _,io
            redirect_stdout(() -> GeoRegions.tableGeoRegions(path=path,warn=false),io)
            seekstart(io)
            read(io,String)
        end
        @test occursin("BOX",table)
        @test occursin("AR6_NEU",table)

        @test GeoRegions.isgeoshape(rect(10,31,1,17),path=path)
        @test GeoRegions.isgeoshape(rect(10,31,1,17),path=path,returnID=true) == "BOX"
        @test GeoRegions.isgeoshape([10,31,31,10],[1,1,17,17],path=path,returnID=true) == "BOX"
        @test !GeoRegions.isgeoshape(rect(11,31,1,17),path=path)

        @test_throws "has the same shape" rect(10,31,1,17, ID="BOX2", pID="GLB", name="Box", path=path, save=true)
        @test_throws "already been defined" rect(11,31,1,17, ID="BOX", pID="GLB", name="Box", path=path, save=true)

    end

end

@testset "Test that creating a GeoRegion keeps the log level" begin

    disable_logging(Logging.Info)
    disabled = Base.CoreLogging._min_enabled_level[]
    rect(0,1,0,1)
    @test Base.CoreLogging._min_enabled_level[] == disabled

    # an error inside the constructor must not change it either
    @test_throws "same length" GeoRegion([0,1],[0])
    @test Base.CoreLogging._min_enabled_level[] == disabled

    disable_logging(Logging.Debug)    # restore the default

end
