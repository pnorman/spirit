-- ---------------------------------------------------------------------------
--
-- Theme: spirit
-- Topic: places
--
-- ---------------------------------------------------------------------------

local common = require ('themes.spirit.common')

local themepark, theme, cfg = ...

themepark:add_table{
    name = 'settlements',
    ids_type = 'any',
    way_area, 'real',
    geom = 'point',
    columns = themepark:columns({
        { column = 'names', type = 'jsonb' },
        { column = 'place', type = 'text' },
        { column = 'way_area', type = 'real' },
    }),
}

themepark:add_proc('node', function(object, data)
    local place
    if object.tags.place == 'city' then
        place = 'city'
    elseif object.tags.place == 'town' then
        place = 'town'
    elseif object.tags.place == 'village' then
        place = 'village'
    elseif object.tags.place == 'hamlet' then
        place = 'hamlet'
    elseif object.tags.place == 'isolated_dwelling' then
        place = 'isolated_dwelling'
    end

    if place ~= nil then
        local a = {
            geom = object:as_point(),
            place = place,
            names = common.get_names(object.tags) }
        themepark:add_debug_info(a, object.tags)
        themepark:insert('settlements', a)
    end
end)

themepark:add_proc('area', function(object, data)
    local place
    if object.tags.place == 'city' then
        place = 'city'
    elseif object.tags.place == 'town' then
        place = 'town'
    elseif object.tags.place == 'village' then
        place = 'village'
    elseif object.tags.place == 'hamlet' then
        place = 'hamlet'
    elseif object.tags.place == 'isolated_dwelling' then
        place = 'isolated_dwelling'
    end

    if place ~= nil then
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
            local g = best_geom:transform(3857)
            local a = {
                a.geom = g:pole_of_inaccessibility(),
                way_area = g:area(),
                place = place,
                names = common.get_names(object.tags) }
            themepark:add_debug_info(a, object.tags)
            themepark:insert('settlements', a)
        end
    end
end)
