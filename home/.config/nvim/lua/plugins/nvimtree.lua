return {
    {
        "nvim-tree/nvim-tree.lua",
        opts = {
            update_focused_file = {
                enable = true,
                update_root = true,
            },

            respect_buf_cwd = true,
            sync_root_with_cwd = true,

            git = {
                enable = true,
            },
        },
    },
}
