-- What acnh_mouth knows of the character maker (3.0.3)
return require("@acnh").define({
    CharaMakeSeq = {
        fields = {
            face = "0x314 FaceParams",
            mouths = "0xbc0 ObjArray<u32>",
            iconTextures = "0xff0 void",
            request = "0x1cfcc Request",
        },
        methods = {
            enableGroup = "0x2ba7fe0 void(u32 group, u32 enable, u32 mode)",
        },
        functions = { fillMouths = "0x2b8fe60 void(ObjArray<u32>* mouths)" },
    },
    Request = { size = 12, fields = { state = "0x0 s32", item = "0x4 s32", category = "0x8 s32" } },
    FaceParams = { size = 12, fields = { mouth = "0x5 u8" } },
    MakeParamMgr = {
        fields = { mouths = "0x38 Table*" },
        functions = { instance = "0x808ca8 MakeParamMgr*(void* heap)" },
    },
    PlayerIcon = {
        fields = { textures = "0x208 void*", parts = "0x228 IconPart[7]" },
        methods = {
            render = "0x2fc37ac void(FaceParams* face)",
            moveFrom = "0x2fc3ff0 void(PlayerIcon* other, FaceParams* face)",
            release = "0x2fc4398 void()",
            tick = "0x2fc47d8 void()",
        },
        functions = { find = "0x2baaf20 PlayerIcon*(OffsetList<Control>* children)" },
    },
    IconPart = { size = 0x50, methods = { reset = "0x2fc3694 void()" } },
})
