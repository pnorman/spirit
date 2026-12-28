-- ---------------------------------------------------------------------------
--
-- Theme: shortbread_v1
-- Topic: water
--
-- ---------------------------------------------------------------------------

local themepark, theme, cfg = ...
local expire = require('expire')
local common = require('themes.spirit.common')

-- ---------------------------------------------------------------------------

local waterway_values = { "river", "canal", "stream", "ditch" }

local bridge_values = {
    'yes', 'viaduct', 'boardwalk', 'cantilever', 'covered', 'low_water_crossing', 'movable', 'trestle'
}

local tunnel_values = { 'yes', 'building_passage' }

-- ---------------------------------------------------------------------------

themepark:add_table{
    name = 'water_areas',
    ids_type = 'area',
    geom = 'multipolygon',
    columns = themepark:columns({
        { column = 'kind', type = 'text', not_null = true },
        { column = 'way_area', type = 'real' },
    }),
    tags = {
        { key = 'landuse', values = { 'basin', 'reservoir' }, on = 'a' },
        { key = 'natural', values = { 'water', 'glacier' }, on = 'a' },
        { key = 'water', value = 'river', on = 'a' },
        { key = 'waterway', values = { 'riverbank', 'dock', 'canal' }, on = 'a' },
    },
    tiles = {
        minzoom = 5
    },
    expire = expire.shortbread(4, 14, 'water_polygons', 'full-area')
}

themepark:add_table{
    name = 'water_area_labels',
    ids_type = 'area',
    geom = 'point',
    columns = themepark:columns({
        { column = 'names', type = 'jsonb' },
        { column = 'kind', type = 'text', not_null = true },
        { column = 'way_area', type = 'real' },
    }),
    tiles = {
        minzoom = 5,
        order_by = 'way_area',
        order_dir = 'desc',
    },
    expire = expire.shortbread(5, 14, 'water_polygons_labels', 'full-area')
}

themepark:add_table{
    name = 'water_lines',
    ids_type = 'way',
    geom = 'linestring',
    columns = themepark:columns({
        { column = 'kind', type = 'text', not_null = true },
        { column = 'tunnel', type = 'bool', not_null = true },
        { column = 'bridge', type = 'bool', not_null = true },
        { column = 'layer', type = 'int', not_null = true },
        { column = 'minzoom', type = 'int', not_null = true, tiles = 'minzoom' },
    }),
    tags = {
        { key = 'bridge', values = bridge_values, on = 'w' },
        { key = 'covered', value = 'yes', on = 'w' },
        { key = 'tunnel', values = tunnel_values, on = 'w' },
        { key = 'waterway', values = waterway_values, on = 'w' },
    },
    tiles = {
        minzoom = 9,
        order_by = 'layer',
        order_dir = 'asc',
    },
    expire = expire.shortbread(9, 14, 'water_lines', 'boundary-only')
}

themepark:add_table{
    name = 'water_lines_labels',
    ids_type = 'way',
    geom = 'linestring',
    columns = themepark:columns({
        { column = 'names', type = 'jsonb' },
        { column = 'kind', type = 'text', not_null = true },
        { column = 'minzoom', type = 'int', not_null = true },
    }),
    tiles = {
        minzoom = 12,
    },
    expire = expire.shortbread(12, 14, 'water_lines_labels', 'boundary-only')
}

-- ---------------------------------------------------------------------------

local check_waterway = osm2pgsql.make_check_values_func(waterway_values)

local round = function(value)
    return math.floor(value + 0.5)
end

local get_bridge_value = osm2pgsql.make_check_values_func(bridge_values, false)

-- ---------------------------------------------------------------------------

themepark:add_proc('way', function(object, data)
    local t = object.tags
    local waterway = t.waterway
    if check_waterway(waterway) then
        local names = common.get_names(t)
        local a = {
            names = names,
            kind = waterway,
            geom = object:as_linestring(),
            layer = data.core.layer,
            bridge = get_bridge_value(t.bridge),
            tunnel = false,
        }

        if t.tunnel == 'yes' or t.tunnel == 'building_passage' or t.covered == 'yes' then
            a.tunnel = true
        end

        if a.kind == 'stream' or a.kind == 'ditch' then
            a.minzoom = 14
        else
            a.minzoom = 9
        end

        themepark:add_debug_info(a, t)
        themepark:insert('water_lines', a)

        if next(names) ~= nil then
            themepark:insert('water_lines_labels', a)
        end
    end
end)

themepark:add_proc('area', function(object, data)
    local t = object.tags
    local names = common.get_names(t)
    local kind

    if t.natural == 'glacier' then
        kind = 'glacier'
    elseif t.natural == 'water' then
        if t.water == 'river' then
            kind = 'river'
        else
            kind = 'water'
        end
    elseif t.waterway == 'riverbank' then
        kind = 'river'
    elseif t.waterway == 'dock' or t.waterway == 'canal' then
        kind = t.waterway
    elseif t.landuse == 'basin' or t.landuse == 'reservoir' then
        kind = t.landuse
    end

    if not kind then
        return
    end

    local g = object:as_area():transform(3857)
    local a = {
        names = names,
        kind = kind,
        way_area = round(g:area()),
        geom = g
    }
    themepark:insert('water_areas', a)

    if next(names) ~= nil then
        local best_geom
        local best_area = 0
        for sgeom in object:as_multipolygon():geometries() do
            local this_area = sgeom:spherical_area()
            if this_area > best_area then
                best_area = this_area
                best_geom = sgeom
            end
        end

        if best_geom then
            g = best_geom:transform(3857)
            a.geom = g:pole_of_inaccessibility()
            a.way_area = round(g:area())
            themepark:insert('water_area_labels', a)
        end
    end
end)

-- ---------------------------------------------------------------------------
