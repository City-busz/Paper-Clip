/* Thumbnailer.vala
 *
 * Copyright 2023 Diego Iván <diegoivan.mae@gmail.com>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

public class PaperClip.Services.Thumbnailer {
    private float area_threshold = 2.5f;

    private int _max_size;
    public int max_size {
        get {
            return _max_size;
        } set {
            _max_size = value;
        }
    }
    private Gdk.MemoryFormat? _default_format = null;
    private Gdk.MemoryFormat default_format {
        get {
            if (_default_format == null) {
                if (BYTE_ORDER == LITTLE_ENDIAN) {
                    _default_format = B8G8R8A8_PREMULTIPLIED;
                } else {
                    _default_format = A8R8G8B8_PREMULTIPLIED;
                }
            }
            return _default_format;
        }
    }

    protected static Thumbnailer? instance = null;
    public static Thumbnailer get_default () {
        if (instance == null) {
            instance = new Thumbnailer ();
        }
        return instance;
    }

    [CCode (has_construct_function = false)]
    protected Thumbnailer () {
    }

    public async Gdk.Texture create_thumbnail (Poppler.Page page) throws Error {
        float max_area = max_size * max_size * area_threshold;
        double height, width, image_area;
        page.get_size (out width, out height);
        image_area = width * height;

        double scale_factor = 1.0;
        if (image_area >= max_area) {
            scale_factor = Math.sqrt (max_area / image_area);
        }

        int scaled_width = int.max (1, (int) Math.ceil (width * scale_factor));
        int scaled_height = int.max (1, (int) Math.ceil (height * scale_factor));

        debug (@"Rendering thumbnail at scale $scale_factor");
        debug (@"Height: $height -> $scaled_height. Width: $width -> $scaled_width");

        var surface = new Cairo.ImageSurface (
            Cairo.Format.ARGB32,
            scaled_width,
            scaled_height
        );
        var context = new Cairo.Context (surface);
        context.scale (scale_factor, scale_factor);

        // Lets render in a separate thread, it is expensive.
        yield ThreadManager.run_in_thread<void> (() => page.render (context));

        return yield ThreadManager.run_in_thread<Gdk.Texture> (() => load_memory (surface));
    }

    private Gdk.Texture load_memory (Cairo.ImageSurface surface) throws Error {
        int height = surface.get_height (), width = surface.get_width ();
        size_t size = height * width * 4;
        var bytes = new Bytes.take (create_sized_copy (surface.get_data (), size));
        var memory_texture = new Gdk.MemoryTexture (width, height, default_format, bytes,
                                                    surface.get_stride ());
        return memory_texture;
    }

    private uint8[] create_sized_copy ([CCode (array_length = false)]uint8[] data, size_t size) {
        uint8[] copy = new uint8[size];
        for (size_t i = 0; i < size; i++) {
            copy[i] = data[i];
        }
        return copy;
    }
}
